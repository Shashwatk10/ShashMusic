#include "flutter_window.h"

#include <cstdio>
#include <optional>
#include <propkey.h>
#include <shobjidl.h>
#include <string>

#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>

#include "flutter/generated_plugin_registrant.h"

namespace {

struct FullscreenRestoreState {
  bool is_fullscreen = false;
  bool was_maximized = false;
  LONG style = 0;
  WINDOWPLACEMENT placement{sizeof(WINDOWPLACEMENT)};
};

FullscreenRestoreState g_fullscreen_state;

std::string FormatWindowGeom(HWND hwnd, HWND child, const char* tag) {
  RECT wr{}, cr{}, chr{};
  GetWindowRect(hwnd, &wr);
  GetClientRect(hwnd, &cr);
  POINT pt{0, 0};
  ClientToScreen(hwnd, &pt);
  if (child) {
    GetWindowRect(child, &chr);
  }
  MONITORINFO mi{sizeof(MONITORINFO)};
  GetMonitorInfo(MonitorFromWindow(hwnd, MONITOR_DEFAULTTONEAREST), &mi);
  LONG style = GetWindowLong(hwnd, GWL_STYLE);
  BOOL zoomed = IsZoomed(hwnd);
  char buf[512];
  std::snprintf(
      buf, sizeof(buf),
      "%s mon=(%ld,%ld,%ld,%ld) win=(%ld,%ld,%ld,%ld) "
      "client=(%ldx%ld @ %ld,%ld) child=(%ld,%ld,%ld,%ld) "
      "style=0x%lx zoomed=%d topInset=%ld",
      tag, mi.rcMonitor.left, mi.rcMonitor.top, mi.rcMonitor.right,
      mi.rcMonitor.bottom, wr.left, wr.top, wr.right, wr.bottom,
      cr.right - cr.left, cr.bottom - cr.top, pt.x, pt.y, chr.left, chr.top,
      chr.right, chr.bottom, static_cast<unsigned long>(style), zoomed ? 1 : 0,
      pt.y - wr.top);
  return std::string(buf);
}

std::string SetBorderlessFullscreen(HWND hwnd, HWND child, bool enable) {
  if (enable == g_fullscreen_state.is_fullscreen) {
    return FormatWindowGeom(hwnd, child, enable ? "noop_enter" : "noop_exit");
  }
  std::string before =
      FormatWindowGeom(hwnd, child, enable ? "enter_before" : "exit_before");
  if (enable) {
    g_fullscreen_state.placement.length = sizeof(WINDOWPLACEMENT);
    GetWindowPlacement(hwnd, &g_fullscreen_state.placement);
    g_fullscreen_state.style = GetWindowLong(hwnd, GWL_STYLE);
    g_fullscreen_state.was_maximized = IsZoomed(hwnd) != FALSE;

    MONITORINFO mi{sizeof(MONITORINFO)};
    if (GetMonitorInfo(MonitorFromWindow(hwnd, MONITOR_DEFAULTTONEAREST), &mi)) {
      const LONG monW = mi.rcMonitor.right - mi.rcMonitor.left;
      const LONG monH = mi.rcMonitor.bottom - mi.rcMonitor.top;
      // Set flag before SetWindowLong/SetWindowPos so WM_NCCALCSIZE removes all
      // maximized/titlebar insets on the very first frame.
      g_fullscreen_state.is_fullscreen = true;
      SetWindowLong(
          hwnd, GWL_STYLE,
          (g_fullscreen_state.style & ~(WS_OVERLAPPEDWINDOW | WS_MAXIMIZE)) |
              WS_POPUP);
      SetWindowPos(hwnd, HWND_TOP, mi.rcMonitor.left, mi.rcMonitor.top, monW,
                   monH, SWP_NOOWNERZORDER | SWP_FRAMECHANGED | SWP_SHOWWINDOW);
      if (child) {
        MoveWindow(child, 0, 0, monW, monH, TRUE);
      }
    }
  } else {
    g_fullscreen_state.is_fullscreen = false;
    SetWindowLong(hwnd, GWL_STYLE, g_fullscreen_state.style & ~WS_MAXIMIZE);
    SetWindowPlacement(hwnd, &g_fullscreen_state.placement);
    if (g_fullscreen_state.was_maximized) {
      ShowWindow(hwnd, SW_MAXIMIZE);
    }
    SetWindowPos(hwnd, nullptr, 0, 0, 0, 0,
                 SWP_NOMOVE | SWP_NOSIZE | SWP_NOZORDER | SWP_NOOWNERZORDER |
                     SWP_FRAMECHANGED);
    RECT cr{};
    GetClientRect(hwnd, &cr);
    if (child) {
      MoveWindow(child, 0, 0, cr.right - cr.left, cr.bottom - cr.top, TRUE);
    }
  }
  std::string after =
      FormatWindowGeom(hwnd, child, enable ? "enter_after" : "exit_after");
  return before + " | " + after;
}

std::string WideToUtf8(const wchar_t* wide) {
  if (!wide) return "";
  int len = WideCharToMultiByte(CP_UTF8, 0, wide, -1, nullptr, 0, nullptr, nullptr);
  if (len <= 1) return "";
  std::string out(len - 1, '\0');
  WideCharToMultiByte(CP_UTF8, 0, wide, -1, out.data(), len, nullptr, nullptr);
  return out;
}

std::wstring Utf8ToWide(const std::string& utf8) {
  if (utf8.empty()) return L"";
  int len = MultiByteToWideChar(CP_UTF8, 0, utf8.c_str(), -1, nullptr, 0);
  if (len <= 1) return L"";
  std::wstring out(len - 1, L'\0');
  MultiByteToWideChar(CP_UTF8, 0, utf8.c_str(), -1, out.data(), len);
  return out;
}

std::optional<std::string> ShowNativeDialog(HWND owner, bool pick_folder,
                                            const std::wstring& title,
                                            bool pick_image = false) {
  IFileOpenDialog* dialog = nullptr;
  HRESULT hr = CoCreateInstance(CLSID_FileOpenDialog, nullptr,
                                CLSCTX_INPROC_SERVER, IID_PPV_ARGS(&dialog));
  if (FAILED(hr) || !dialog) return std::nullopt;

  DWORD options = 0;
  dialog->GetOptions(&options);
  options |= FOS_FORCEFILESYSTEM | FOS_NOCHANGEDIR;
  if (pick_folder) {
    options |= FOS_PICKFOLDERS;
  } else {
    options |= FOS_FILEMUSTEXIST | FOS_PATHMUSTEXIST;
  }
  dialog->SetOptions(options);
  if (!title.empty()) {
    dialog->SetTitle(title.c_str());
  }

  if (!pick_folder) {
    if (pick_image) {
      COMDLG_FILTERSPEC filters[] = {
          {L"Image Files", L"*.png;*.jpg;*.jpeg;*.webp;*.bmp"},
          {L"All Files", L"*.*"},
      };
      dialog->SetFileTypes(2, filters);
    } else {
      COMDLG_FILTERSPEC filters[] = {
          {L"Audio & Playlist Files",
           L"*.mp3;*.flac;*.m4a;*.aac;*.ogg;*.opus;*.wav;*.wma;*.aiff;*.ape;*.wv;*.m3u;*.m3u8"},
          {L"All Files", L"*.*"},
      };
      dialog->SetFileTypes(2, filters);
    }
  }

  hr = dialog->Show(owner);
  std::optional<std::string> result;
  if (SUCCEEDED(hr)) {
    IShellItem* item = nullptr;
    if (SUCCEEDED(dialog->GetResult(&item)) && item) {
      PWSTR path = nullptr;
      if (SUCCEEDED(item->GetDisplayName(SIGDN_FILESYSPATH, &path)) && path) {
        result = WideToUtf8(path);
        CoTaskMemFree(path);
      }
      item->Release();
    }
  }

  dialog->Release();
  return result;
}

}  // namespace

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  RECT frame = GetClientArea();

  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());

  // Native Win32 file/folder picker channel (safe C++ COM lifecycle).
  auto channel =
      std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
          flutter_controller_->engine()->messenger(),
          "shash_music/platform_dialogs",
          &flutter::StandardMethodCodec::GetInstance());

  HWND hwnd = GetHandle();
  // Match the process AppUserModelID on the window so Windows SMTC and docks
  // group the window and media session together.
  {
    IPropertyStore* pps = nullptr;
    if (SUCCEEDED(SHGetPropertyStoreForWindow(hwnd, IID_PPV_ARGS(&pps))) &&
        pps) {
      PROPVARIANT pv;
      PropVariantInit(&pv);
      pv.vt = VT_LPWSTR;
      pv.pwszVal = const_cast<LPWSTR>(L"ShashwatKushwaha.ShashMusic");
      pps->SetValue(PKEY_AppUserModel_ID, pv);
      pps->Release();
    }
  }
  HWND child_hwnd = flutter_controller_->view()->GetNativeWindow();
  channel->SetMethodCallHandler(
      [hwnd, child_hwnd](
          const flutter::MethodCall<flutter::EncodableValue>& call,
          std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
              result) {
        std::wstring title = L"Select";
        if (const auto* args =
                std::get_if<flutter::EncodableMap>(call.arguments())) {
          auto it = args->find(flutter::EncodableValue("title"));
          if (it != args->end()) {
            if (const auto* s = std::get_if<std::string>(&it->second)) {
              title = Utf8ToWide(*s);
            }
          }
        }

        if (call.method_name() == "pickFolder") {
          auto picked = ShowNativeDialog(hwnd, true, title);
          if (picked.has_value()) {
            result->Success(flutter::EncodableValue(*picked));
          } else {
            result->Success();
          }
        } else if (call.method_name() == "pickAudioFile") {
          auto picked = ShowNativeDialog(hwnd, false, title, false);
          if (picked.has_value()) {
            result->Success(flutter::EncodableValue(*picked));
          } else {
            result->Success();
          }
        } else if (call.method_name() == "pickImageFile") {
          auto picked = ShowNativeDialog(hwnd, false, title, true);
          if (picked.has_value()) {
            result->Success(flutter::EncodableValue(*picked));
          } else {
            result->Success();
          }
        } else if (call.method_name() == "setBorderlessFullscreen") {
          bool enabled = false;
          if (const auto* args =
                  std::get_if<flutter::EncodableMap>(call.arguments())) {
            auto it = args->find(flutter::EncodableValue("enabled"));
            if (it != args->end()) {
              if (const auto* b = std::get_if<bool>(&it->second)) {
                enabled = *b;
              }
            }
          }
          auto diag = SetBorderlessFullscreen(hwnd, child_hwnd, enabled);
          result->Success(flutter::EncodableValue(diag));
        } else {
          result->NotImplemented();
        }
      });
  // Keep channel alive for the lifetime of the controller via leak-safe static or member;
  // Standard MethodChannel handlers are retained by the binary messenger, so release ownership cleanly.
  channel.release();

  smtc_bridge_ = std::make_unique<SmtcBridge>(
      hwnd, flutter_controller_->engine()->messenger());

  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  flutter_controller_->engine()->SetNextFrameCallback([&]() {
    this->Show();
  });

  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::OnDestroy() {
  smtc_bridge_.reset();
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  if (message == WM_NCCALCSIZE && wparam == TRUE &&
      g_fullscreen_state.is_fullscreen) {
    return 0;
  }
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  switch (message) {
    case WM_FONTCHANGE:
      flutter_controller_->engine()->ReloadSystemFonts();
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
