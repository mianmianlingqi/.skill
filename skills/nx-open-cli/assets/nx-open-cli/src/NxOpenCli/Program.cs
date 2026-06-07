using System.Text.Json;
using NxOpenCli.Commands;
using NxOpenCli.Models;

var app = new CliApplication(args);
return app.Run();

internal sealed class CliApplication
{
    private readonly string[] _args;
    private readonly JsonSerializerOptions _jsonOptions;

    public CliApplication(string[] args)
    {
        _args = args;
        _jsonOptions = new JsonSerializerOptions
        {
            WriteIndented = true
        };
    }

    public int Run()
    {
        try
        {
            var context = CliContext.Parse(_args);
            var result = Execute(context);
            Console.WriteLine(JsonSerializer.Serialize(result, _jsonOptions));
            return result.Ok ? 0 : 1;
        }
        catch (Exception ex)
        {
            var result = CommandResult.Fail("cli", "unhandled_exception", $"命令执行失败：{ex.Message}");
            result.Logs.Add(ex.ToString());
            Console.WriteLine(JsonSerializer.Serialize(result, _jsonOptions));
            return 1;
        }
    }

    private static CommandResult Execute(CliContext context)
    {
        if (context.Positionals.Count == 0)
        {
            return HelpCommands.GetHelpResult();
        }

        var command = context.Positionals[0].ToLowerInvariant();
        return command switch
        {
            "doctor" => SessionCommands.Doctor(context),
            "session" => ExecuteSession(context),
            "part" => ExecutePart(context),
            "component" => ExecuteComponent(context),
            "help" => HelpCommands.GetHelpResult(),
            _ => CommandResult.Fail("cli", "unknown_command", $"未知命令：{command}")
        };
    }

    private static CommandResult ExecuteSession(CliContext context)
    {
        if (context.Positionals.Count >= 2 && context.Positionals[1].Equals("info", StringComparison.OrdinalIgnoreCase))
        {
            return SessionCommands.Info(context);
        }

        return CommandResult.Fail("session", "unknown_subcommand", "未知的 session 子命令，当前仅支持：info");
    }

    private static CommandResult ExecutePart(CliContext context)
    {
        if (context.Positionals.Count >= 2 && context.Positionals[1].Equals("open", StringComparison.OrdinalIgnoreCase))
        {
            return PartCommands.Open(context);
        }

        return CommandResult.Fail("part", "unknown_subcommand", "未知的 part 子命令，当前仅支持：open");
    }

    private static CommandResult ExecuteComponent(CliContext context)
    {
        if (context.Positionals.Count >= 2 && context.Positionals[1].Equals("move", StringComparison.OrdinalIgnoreCase))
        {
            return ComponentCommands.Move(context);
        }

        if (context.Positionals.Count >= 2 && context.Positionals[1].Equals("pose", StringComparison.OrdinalIgnoreCase))
        {
            return ComponentCommands.Pose(context);
        }

        if (context.Positionals.Count >= 2 && context.Positionals[1].Equals("list", StringComparison.OrdinalIgnoreCase))
        {
            return ComponentCommands.List(context);
        }

        return CommandResult.Fail("component", "unknown_subcommand", "未知的 component 子命令，当前支持：move、pose、list");
    }
}

internal sealed record CliContext(
    bool JsonOutput,
    bool Apply,
    IReadOnlyList<string> Positionals,
    IReadOnlyDictionary<string, string> Options)
{
    public static CliContext Parse(string[] args)
    {
        var jsonOutput = false;
        var apply = false;
        var positionals = new List<string>();
        var options = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);

        for (var i = 0; i < args.Length; i++)
        {
            var arg = args[i];
            if (arg.Equals("--json", StringComparison.OrdinalIgnoreCase))
            {
                jsonOutput = true;
                continue;
            }

            if (arg.Equals("--apply", StringComparison.OrdinalIgnoreCase))
            {
                apply = true;
                continue;
            }

            if (arg.StartsWith("--", StringComparison.Ordinal))
            {
                var key = arg[2..];
                if (i + 1 >= args.Length || args[i + 1].StartsWith("--", StringComparison.Ordinal))
                {
                    options[key] = "true";
                    continue;
                }

                options[key] = args[i + 1];
                i++;
                continue;
            }

            positionals.Add(arg);
        }

        return new CliContext(jsonOutput, apply, positionals, options);
    }

    public string? GetOption(string key)
    {
        return Options.TryGetValue(key, out var value) ? value : null;
    }
}
