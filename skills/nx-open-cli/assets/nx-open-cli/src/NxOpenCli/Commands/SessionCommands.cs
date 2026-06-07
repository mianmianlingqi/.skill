using System.Diagnostics;
using NxOpenCli.Models;

namespace NxOpenCli.Commands;

internal static class SessionCommands
{
    public static CommandResult Doctor(CliContext context)
    {
        var result = BuildEnvironmentResult("doctor");
        result.Logs.Add("已完成本机 NX 环境探测。");
        return result;
    }

    public static CommandResult Info(CliContext context)
    {
        var result = BuildEnvironmentResult("session info");
        result.Logs.Add("当前版本尚未附着真实 NX Open 会话对象。");
        return result;
    }

    private static CommandResult BuildEnvironmentResult(string command)
    {
        var nxRoot = DetectNxRoot();
        var processNames = new[] { "ugraf", "ugraf64", "run_journal" };
        var running = processNames
            .Select(name => new
            {
                name,
                count = SafeCount(name)
            })
            .Where(x => x.count > 0)
            .ToArray();

        var result = CommandResult.Success(command, new
        {
            nxRoot,
            nxRootExists = !string.IsNullOrWhiteSpace(nxRoot) && Directory.Exists(nxRoot),
            runningProcesses = running,
            mode = "tia-like-skill-mvp"
        });

        if (string.IsNullOrWhiteSpace(nxRoot) || !Directory.Exists(nxRoot))
        {
            result.Warnings.Add("未探测到可用 NX 根目录。");
        }

        return result;
    }

    private static string DetectNxRoot()
    {
        var candidates = new[]
        {
            Environment.GetEnvironmentVariable("UGII_BASE_DIR"),
            @"E:\software\NX2506",
            @"C:\Program Files\Siemens\NX"
        };

        return candidates.FirstOrDefault(path => !string.IsNullOrWhiteSpace(path) && Directory.Exists(path)) ?? string.Empty;
    }

    private static int SafeCount(string processName)
    {
        try
        {
            return Process.GetProcessesByName(processName).Length;
        }
        catch
        {
            return 0;
        }
    }
}

