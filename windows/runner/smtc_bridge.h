#ifndef RUNNER_SMTC_BRIDGE_H_
#define RUNNER_SMTC_BRIDGE_H_

#include <windows.h>
#include <flutter/binary_messenger.h>

#include <memory>

class SmtcBridge {
 public:
  explicit SmtcBridge(HWND hwnd, flutter::BinaryMessenger* messenger);
  ~SmtcBridge();

 private:
  struct Impl;
  std::unique_ptr<Impl> impl_;
};

#endif  // RUNNER_SMTC_BRIDGE_H_
