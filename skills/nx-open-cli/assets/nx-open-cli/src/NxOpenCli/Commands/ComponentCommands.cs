using System.Globalization;
using NxOpenCli.Models;

namespace NxOpenCli.Commands;

internal static class ComponentCommands
{
    public static CommandResult Move(CliContext context)
    {
        if (context.Positionals.Count < 3)
        {
            return CommandResult.Fail("component move", "missing_component_name", "缺少组件名。用法：component move <componentName> --project <path> --dx <值> --dy <值> --dz <值>");
        }

        var componentName = context.Positionals[2];
        var projectPath = context.GetOption("project");
        if (string.IsNullOrWhiteSpace(projectPath))
        {
            return CommandResult.Fail("component move", "missing_project", "缺少 --project 参数。");
        }

        if (!File.Exists(projectPath))
        {
            return CommandResult.Fail("component move", "project_not_found", $"目标装配文件不存在：{projectPath}");
        }

        string? dxError = null;
        string? dyError = null;
        string? dzError = null;

        if (!TryGetDouble(context, "dx", out var dx, out dxError) ||
            !TryGetDouble(context, "dy", out var dy, out dyError) ||
            !TryGetDouble(context, "dz", out var dz, out dzError))
        {
            return CommandResult.Fail("component move", "invalid_offset", dxError ?? dyError ?? dzError ?? "偏移参数无效。");
        }

        var result = CommandResult.Success("component move", new
        {
            projectPath,
            componentName,
            move = new
            {
                mode = "delta",
                dx,
                dy,
                dz
            },
            applyRequested = context.Apply,
            mode = context.Apply ? "apply-requested" : "dry-run"
        });

        result.Logs.Add($"已解析组件移动请求：{componentName}");
        result.Logs.Add($"目标装配：{projectPath}");
        result.Logs.Add($"位移向量：({dx}, {dy}, {dz}) mm");

        if (!context.Apply)
        {
            result.Logs.Add("当前为 dry-run，仅返回计划动作。");
        }
        else
        {
            result.Warnings.Add("当前版本尚未接入真实 NX Open 组件移动逻辑。");
        }

        return result;
    }

    public static CommandResult Pose(CliContext context)
    {
        if (context.Positionals.Count < 3)
        {
            return CommandResult.Fail("component pose", "missing_component_name", "缺少组件名。用法：component pose <componentName> --project <path>");
        }

        var componentName = context.Positionals[2];
        var projectPath = context.GetOption("project");
        if (string.IsNullOrWhiteSpace(projectPath))
        {
            return CommandResult.Fail("component pose", "missing_project", "缺少 --project 参数。");
        }

        if (!File.Exists(projectPath))
        {
            return CommandResult.Fail("component pose", "project_not_found", $"目标装配文件不存在：{projectPath}");
        }

        var result = CommandResult.Success("component pose", new
        {
            projectPath,
            componentName,
            applyRequested = context.Apply,
            mode = "journal-read"
        });

        result.Logs.Add($"已解析组件位姿读取请求：{componentName}");
        result.Logs.Add($"目标装配：{projectPath}");
        result.Logs.Add("该命令设计为通过真实 NX Open journal 读取组件坐标与姿态。");
        return result;
    }

    public static CommandResult List(CliContext context)
    {
        var projectPath = context.GetOption("project");
        if (string.IsNullOrWhiteSpace(projectPath))
        {
            return CommandResult.Fail("component list", "missing_project", "缺少 --project 参数。");
        }

        if (!File.Exists(projectPath))
        {
            return CommandResult.Fail("component list", "project_not_found", $"目标装配文件不存在：{projectPath}");
        }

        var contains = context.GetOption("contains");
        if (!TryGetInt(context, "limit", 200, out var limit, out var limitError))
        {
            return CommandResult.Fail("component list", "invalid_limit", limitError ?? "limit 参数无效。");
        }

        var result = CommandResult.Success("component list", new
        {
            projectPath,
            contains,
            limit,
            applyRequested = context.Apply,
            mode = "journal-read"
        });

        result.Logs.Add($"已解析组件清单读取请求：{projectPath}");
        if (!string.IsNullOrWhiteSpace(contains))
        {
            result.Logs.Add($"名称过滤：{contains}");
        }
        result.Logs.Add($"返回上限：{limit}");
        result.Logs.Add("该命令设计为通过真实 NX Open journal 输出装配树组件清单。");
        return result;
    }

    private static bool TryGetDouble(CliContext context, string key, out double value, out string? error)
    {
        var raw = context.GetOption(key);
        if (string.IsNullOrWhiteSpace(raw))
        {
            value = 0;
            error = null;
            return true;
        }

        if (double.TryParse(raw, NumberStyles.Float | NumberStyles.AllowLeadingSign, CultureInfo.InvariantCulture, out value))
        {
            error = null;
            return true;
        }

        error = $"参数 --{key} 不是有效数字：{raw}";
        return false;
    }

    private static bool TryGetInt(CliContext context, string key, int defaultValue, out int value, out string? error)
    {
        var raw = context.GetOption(key);
        if (string.IsNullOrWhiteSpace(raw))
        {
            value = defaultValue;
            error = null;
            return true;
        }

        if (int.TryParse(raw, NumberStyles.Integer, CultureInfo.InvariantCulture, out value) && value > 0)
        {
            error = null;
            return true;
        }

        error = $"参数 --{key} 不是有效正整数：{raw}";
        return false;
    }
}
