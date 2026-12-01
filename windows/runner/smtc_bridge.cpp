#include "smtc_bridge.h"

#include <systemmediatransportcontrolsinterop.h>
#include <winrt/Windows.Foundation.h>
#include <winrt/Windows.Media.h>
#include <winrt/Windows.Storage.Streams.h>
#include <winrt/Windows.Storage.h>

#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>

#include <chrono>
#include <string>

namespace {

std::wstring Utf8ToWide(const std::string& utf8) {
  if (utf8.empty()) return L"";
  int len = MultiByteToWideChar(CP_UTF8, 0, utf8.c_str(), -1, nullptr, 0);
  if (len <= 1) return L"";
  std::wstring out(len - 1, L'\0');
  MultiByteToWideChar(CP_UTF8, 0, utf8.c_str(), -1, out.data(), len);
  return out;
}

std::string GetStrArg(const flutter::EncodableMap& args, const char* key) {
  auto it = args.find(flutter::EncodableValue(key));
  if (it != args.end()) {
    if (const auto* s = std::get_if<std::string>(&it->second)) return *s;
  }
  return "";
}

int64_t GetIntArg(const flutter::EncodableMap& args, const char* key) {
  auto it = args.find(flutter::EncodableValue(key));
  if (it != args.end()) {
    if (const auto* v = std::get_if<int64_t>(&it->second)) return *v;
    if (const auto* v32 = std::get_if<int32_t>(&it->second)) return *v32;
  }
  return 0;
}

bool GetBoolArg(const flutter::EncodableMap& args, const char* key) {
  auto it = args.find(flutter::EncodableValue(key));
  if (it != args.end()) {
    if (const auto* b = std::get_if<bool>(&it->second)) return *b;
  }
  return false;
}

}  // namespace

struct SmtcBridge::Impl {
  winrt::Windows::Media::SystemMediaTransportControls smtc{nullptr};
  winrt::event_token button_token{};
  winrt::event_token seek_token{};
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel;

  void Init(HWND hwnd, flutter::BinaryMessenger* messenger) {
    channel =
        std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
            messenger, "shash_music/smtc",
            &flutter::StandardMethodCodec::GetInstance());

    try {
      auto interop = winrt::get_activation_factory<
          winrt::Windows::Media::SystemMediaTransportControls,
          ISystemMediaTransportControlsInterop>();
      winrt::Windows::Media::SystemMediaTransportControls controls{nullptr};
      winrt::check_hresult(interop->GetForWindow(
          hwnd,
          winrt::guid_of<winrt::Windows::Media::SystemMediaTransportControls>(),
          winrt::put_abi(controls)));
      smtc = controls;
      smtc.IsEnabled(true);
      smtc.IsPlayEnabled(true);
      smtc.IsPauseEnabled(true);
      smtc.IsNextEnabled(true);
      smtc.IsPreviousEnabled(true);
      smtc.IsStopEnabled(true);

      button_token = smtc.ButtonPressed(
          [this](auto&&,
                 const winrt::Windows::Media::
                     SystemMediaTransportControlsButtonPressedEventArgs& args) {
            using Btn =
                winrt::Windows::Media::SystemMediaTransportControlsButton;
            const char* method = nullptr;
            switch (args.Button()) {
              case Btn::Play:
                method = "onPlay";
                break;
              case Btn::Pause:
                method = "onPause";
                break;
              case Btn::Next:
                method = "onNext";
                break;
              case Btn::Previous:
                method = "onPrevious";
                break;
              default:
                break;
            }
            if (method && channel) {
              channel->InvokeMethod(method, nullptr);
            }
          });

      seek_token = smtc.PlaybackPositionChangeRequested(
          [this](auto&&,
                 const winrt::Windows::Media::
                     PlaybackPositionChangeRequestedEventArgs& args) {
            if (!channel) return;
            auto ms = std::chrono::duration_cast<std::chrono::milliseconds>(
                          args.RequestedPlaybackPosition())
                          .count();
            channel->InvokeMethod(
                "onSeek",
                std::make_unique<flutter::EncodableValue>(
                    static_cast<int64_t>(ms)));
          });
    } catch (...) {
      smtc = nullptr;
    }

    channel->SetMethodCallHandler(
        [this](const flutter::MethodCall<flutter::EncodableValue>& call,
               std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>>
                   result) {
          if (!smtc) {
            result->Success();
            return;
          }
          const auto* args =
              std::get_if<flutter::EncodableMap>(call.arguments());

          if (call.method_name() == "updateTrack" && args) {
            try {
              auto title = Utf8ToWide(GetStrArg(*args, "title"));
              auto artist = Utf8ToWide(GetStrArg(*args, "artist"));
              auto album = Utf8ToWide(GetStrArg(*args, "album"));
              auto thumb = Utf8ToWide(GetStrArg(*args, "thumbnailPath"));
              auto duration_ms = GetIntArg(*args, "durationMs");

              auto updater = smtc.DisplayUpdater();
              updater.Type(winrt::Windows::Media::MediaPlaybackType::Music);
              auto props = updater.MusicProperties();
              props.Title(title);
              props.Artist(artist);
              props.AlbumTitle(album);

              if (!thumb.empty()) {
                try {
                  auto file_op =
                      winrt::Windows::Storage::StorageFile::GetFileFromPathAsync(
                          thumb);
                  auto file = file_op.get();
                  if (file) {
                    updater.Thumbnail(
                        winrt::Windows::Storage::Streams::
                            RandomAccessStreamReference::CreateFromFile(file));
                  }
                } catch (...) {
                  updater.Thumbnail(nullptr);
                }
              } else {
                updater.Thumbnail(nullptr);
              }
              updater.Update();

              if (duration_ms > 0) {
                winrt::Windows::Media::
                    SystemMediaTransportControlsTimelineProperties timeline;
                timeline.StartTime(std::chrono::milliseconds(0));
                timeline.MinSeekTime(std::chrono::milliseconds(0));
                timeline.EndTime(std::chrono::milliseconds(duration_ms));
                timeline.MaxSeekTime(std::chrono::milliseconds(duration_ms));
                timeline.Position(std::chrono::milliseconds(0));
                smtc.UpdateTimelineProperties(timeline);
              }
            } catch (...) {}
            result->Success();
          } else if (call.method_name() == "clearTrack") {
            try {
              smtc.DisplayUpdater().ClearAll();
              smtc.PlaybackStatus(
                  winrt::Windows::Media::MediaPlaybackStatus::Closed);
            } catch (...) {}
            result->Success();
          } else if (call.method_name() == "updateState" && args) {
            try {
              bool playing = GetBoolArg(*args, "isPlaying");
              auto pos_ms = GetIntArg(*args, "positionMs");
              auto dur_ms = GetIntArg(*args, "durationMs");
              smtc.PlaybackStatus(
                  playing
                      ? winrt::Windows::Media::MediaPlaybackStatus::Playing
                      : winrt::Windows::Media::MediaPlaybackStatus::Paused);
              if (dur_ms > 0) {
                winrt::Windows::Media::
                    SystemMediaTransportControlsTimelineProperties timeline;
                timeline.StartTime(std::chrono::milliseconds(0));
                timeline.MinSeekTime(std::chrono::milliseconds(0));
                timeline.EndTime(std::chrono::milliseconds(dur_ms));
                timeline.MaxSeekTime(std::chrono::milliseconds(dur_ms));
                timeline.Position(std::chrono::milliseconds(pos_ms));
                smtc.UpdateTimelineProperties(timeline);
              }
            } catch (...) {}
            result->Success();
          } else {
            result->NotImplemented();
          }
        });
  }

  ~Impl() {
    if (smtc) {
      try {
        smtc.ButtonPressed(button_token);
        smtc.PlaybackPositionChangeRequested(seek_token);
        smtc.IsEnabled(false);
      } catch (...) {}
    }
  }
};

SmtcBridge::SmtcBridge(HWND hwnd, flutter::BinaryMessenger* messenger)
    : impl_(std::make_unique<Impl>()) {
  impl_->Init(hwnd, messenger);
}

SmtcBridge::~SmtcBridge() = default;
