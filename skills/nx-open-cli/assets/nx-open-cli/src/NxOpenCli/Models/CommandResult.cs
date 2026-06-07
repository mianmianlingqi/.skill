namespace NxOpenCli.Models;

public sealed class CommandResult
{
    public bool Ok { get; set; }
    public string Command { get; set; } = string.Empty;
    public object? Data { get; set; }
    public List<string> Warnings { get; } = [];
    public List<string> Logs { get; } = [];
    public CommandError? Error { get; set; }

    public static CommandResult Success(string command, object? data = null)
    {
        return new CommandResult
        {
            Ok = true,
            Command = command,
            Data = data
        };
    }

    public static CommandResult Fail(string command, string code, string message)
    {
        return new CommandResult
        {
            Ok = false,
            Command = command,
            Error = new CommandError
            {
                Code = code,
                Message = message
            }
        };
    }
}

public sealed class CommandError
{
    public string Code { get; set; } = string.Empty;
    public string Message { get; set; } = string.Empty;
}

