using NxOpenCli.Models;

namespace NxOpenCli.Commands;

internal static class PartCommands
{
    public static CommandResult Open(CliContext context)
    {
        if (context.Positionals.Count < 3)
        {
            return CommandResult.Fail("part open", "missing_path", "缺少目标文件路径。用法：part open <path>");
        }

        var targetPath = context.Positionals[2];
        if (!File.Exists(targetPath))
        {
            return CommandResult.Fail("part open", "file_not_found", $"目标文件不存在：{targetPath}");
        }

        var result = CommandResult.Success("part open", new
        {
            targetPath,
            extension = Path.GetExtension(targetPath),
            applyRequested = context.Apply,
            mode = context.Apply ? "apply-requested" : "dry-run"
        });

        result.Logs.Add($"已校验目标文件存在：{targetPath}");
        if (!context.Apply)
        {
            result.Logs.Add("当前为 dry-run，仅返回计划动作。");
        }
        else
        {
            result.Warnings.Add("当前版本尚未接入真实 NX Open 打开文件逻辑。");
        }

        return result;
    }
}

