using NxOpenCli.Models;

namespace NxOpenCli.Commands;

internal static class HelpCommands
{
    public static CommandResult GetHelpResult()
    {
        var result = CommandResult.Success("help", new
        {
            description = "统一 NX 工作台 CLI 命令帮助",
            examples = new[]
            {
                "doctor",
                "session info",
                @"part open A:\project\demo\model.prt",
                @"component list --project A:\project\demo\assy.prt --contains tray --limit 50",
                @"component pose Tray_00 --project A:\project\demo\assy.prt",
                @"component move model2 --project A:\project\demo\assy.prt --dx 10 --dy 0 --dz -5"
            }
        });
        result.Logs.Add("当前版本已经整合 NX Open C# CLI 与 NX CAD 转换脚本。");
        return result;
    }
}
