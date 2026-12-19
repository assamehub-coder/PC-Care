using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Runtime.InteropServices;
using Microsoft.Win32.SafeHandles;

namespace PcCare {
    public static class Windows {
        public sealed class AppWindow {
            public IntPtr Handle;
            public int ProcessId;
            public bool Minimized;
        }
        private delegate bool EnumCallback(IntPtr hwnd, IntPtr param);
        [DllImport("user32.dll")] private static extern bool EnumWindows(EnumCallback f, IntPtr p);
        [DllImport("user32.dll")] private static extern bool IsWindowVisible(IntPtr h);
        [DllImport("user32.dll")] private static extern bool IsIconic(IntPtr h);
        [DllImport("user32.dll")] private static extern IntPtr GetWindow(IntPtr h, uint cmd);
        [DllImport("user32.dll", EntryPoint="GetWindowLongW")]
        private static extern int GetWindowLong(IntPtr h, int index);
        [DllImport("user32.dll")] private static extern uint GetWindowThreadProcessId(IntPtr h, out int pid);
        [DllImport("dwmapi.dll")] private static extern int DwmGetWindowAttribute(IntPtr h, int key, out int value, int size);
        [DllImport("kernel32.dll", SetLastError=true)]
        private static extern SafeProcessHandle OpenProcess(uint access, bool inherit, int pid);
        [DllImport("kernel32.dll")] private static extern uint GetProcessId(SafeProcessHandle handle);
        [DllImport("kernel32.dll")] private static extern uint WaitForSingleObject(SafeProcessHandle handle, uint timeout);
        [DllImport("kernel32.dll")] private static extern bool GetProcessTimes(SafeProcessHandle handle,
            out long created, out long exited, out long kernel, out long user);
        [DllImport("kernel32.dll", SetLastError=true)]
        private static extern bool TerminateProcess(SafeProcessHandle handle, uint exitCode);

        public static bool StillOwns(IntPtr hwnd, int pid) {
            int owner;
            return GetWindowThreadProcessId(hwnd, out owner) != 0 && owner == pid;
        }

        public static AppWindow[] AppWindows() {
            var result = new List<AppWindow>();
            bool ok = EnumWindows(delegate(IntPtr hwnd, IntPtr ignored) {
                if (GetWindow(hwnd, 4) != IntPtr.Zero || (GetWindowLong(hwnd, -20) & 0x80) != 0) return true;
                bool visible = IsWindowVisible(hwnd);
                int cloaked;
                if (!visible && (DwmGetWindowAttribute(hwnd, 14, out cloaked, 4) != 0 || cloaked == 0)) return true;
                int owner;
                if (GetWindowThreadProcessId(hwnd, out owner) != 0 && owner > 0)
                    result.Add(new AppWindow { Handle = hwnd, ProcessId = owner, Minimized = IsIconic(hwnd) });
                return true;
            }, IntPtr.Zero);
            if (!ok) throw new InvalidOperationException("Windows enumeration failed; no action taken.");
            return result.ToArray();
        }

        public static bool EndAfterReview(int pid, long expectedStart, IntPtr formerWindow) {
            const uint access = 0x00100000 | 0x1000 | 0x0001;
            using (var handle = OpenProcess(access, false, pid)) {
                long start, exit, kernel, user;
                if (handle.IsInvalid || GetProcessId(handle) != (uint)pid ||
                    WaitForSingleObject(handle, 0) != 258 ||
                    !GetProcessTimes(handle, out start, out exit, out kernel, out user) ||
                    start != expectedStart) return false;
                if (StillOwns(formerWindow, pid) ||
                    Array.Exists(AppWindows(), w => w.ProcessId == pid)) return false;
                return TerminateProcess(handle, 1);
            }
        }
    }
}
