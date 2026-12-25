using System;
using System.Diagnostics;
using System.IO;
using System.Reflection;
using System.Windows.Forms;
[assembly: AssemblyTitle("Codex 技能同步")]
[assembly: AssemblyVersion("1.3.0.0")]
static class Launcher {
    [STAThread]
    static int Main(string[] args) {
        string folder = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),
            "CodexPersonalSkills", "run-" + Guid.NewGuid().ToString("N"));
        string[] files = { "Window.ps1", "Sync.ps1", "Restore.cmd" };
        bool preview = args.Length == 1 && args[0] == "--preview";
        try {
            Directory.CreateDirectory(folder);
            foreach (string file in files) {
                using (var src = Assembly.GetExecutingAssembly().GetManifestResourceStream(file))
                using (var dst = new FileStream(Path.Combine(folder,file), FileMode.CreateNew, FileAccess.Write))
                    src.CopyTo(dst);
            }
            string shell = Path.Combine(Environment.SystemDirectory, @"WindowsPowerShell\v1.0\powershell.exe");
            var start = new ProcessStartInfo(shell, "-NoProfile -STA -ExecutionPolicy Bypass -File \"" +
                Path.Combine(folder,"Window.ps1") + "\"" + (preview ? " -Preview skill-sync-preview.png" : ""));
            start.UseShellExecute = false;
            start.CreateNoWindow = true;
            if (!preview) start.WorkingDirectory = folder;
            using (var child = Process.Start(start)) {
                child.WaitForExit();
                if (child.ExitCode != 0) throw new Exception("Windows PowerShell 启动失败，退出码 " + child.ExitCode);
            }
            return 0;
        } catch (Exception ex) {
            if (!preview) MessageBox.Show(ex.Message, "Codex 技能同步", MessageBoxButtons.OK, MessageBoxIcon.Error);
            return 1;
        } finally {
            try {
                foreach (string file in files) File.Delete(Path.Combine(folder,file));
                Directory.Delete(folder);
            } catch (IOException) {} catch (UnauthorizedAccessException) {}
        }
    }
}



