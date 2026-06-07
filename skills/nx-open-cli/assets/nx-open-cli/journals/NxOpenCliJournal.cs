using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Text;
using NXOpen;
using NXOpen.Assemblies;

public class NxOpenCliJournal
{
    private sealed class CliContext
    {
        public bool JsonOutput;
        public bool Apply;
        public readonly List<string> Positionals = new List<string>();
        public readonly Dictionary<string, string> Options = new Dictionary<string, string>(StringComparer.OrdinalIgnoreCase);

        public string GetOption(string key)
        {
            string value;
            return Options.TryGetValue(key, out value) ? value : null;
        }
    }

    public static int Main(string[] args)
    {
        string outPath = null;

        try
        {
            var context = ParseArgs(args);
            outPath = context.GetOption("out");
            var result = Execute(context);
            EmitResult(outPath, SerializeJson(result));
            return Convert.ToInt32(result["Ok"]);
        }
        catch (Exception ex)
        {
            var errorResult = new Dictionary<string, object>
            {
                { "Ok", false },
                { "Command", "journal" },
                { "Data", null },
                { "Warnings", new string[0] },
                { "Logs", new [] { ex.ToString() } },
                { "Error", new Dictionary<string, object>
                    {
                        { "Code", "journal_exception" },
                        { "Message", "NX Open journal 执行失败：" + ex.Message }
                    }
                }
            };

            EmitResult(outPath, SerializeJson(errorResult));
            return 1;
        }
    }

    private static CliContext ParseArgs(string[] args)
    {
        var context = new CliContext();

        for (int i = 0; i < args.Length; i++)
        {
            string arg = args[i];
            if (string.Equals(arg, "--json", StringComparison.OrdinalIgnoreCase))
            {
                context.JsonOutput = true;
                continue;
            }

            if (string.Equals(arg, "--apply", StringComparison.OrdinalIgnoreCase))
            {
                context.Apply = true;
                continue;
            }

            if (arg.StartsWith("--", StringComparison.Ordinal))
            {
                string key = arg.Substring(2);
                if (i + 1 >= args.Length || args[i + 1].StartsWith("--", StringComparison.Ordinal))
                {
                    context.Options[key] = "true";
                    continue;
                }

                context.Options[key] = args[i + 1];
                i++;
                continue;
            }

            context.Positionals.Add(arg);
        }

        return context;
    }

    private static Dictionary<string, object> Execute(CliContext context)
    {
        if (context.Positionals.Count == 0)
        {
            return Fail("journal", "missing_command", "缺少命令。");
        }

        string command = context.Positionals[0].ToLowerInvariant();
        if (command == "doctor")
        {
            return Doctor();
        }

        if (command == "session" && context.Positionals.Count >= 2 &&
            string.Equals(context.Positionals[1], "info", StringComparison.OrdinalIgnoreCase))
        {
            return SessionInfo();
        }

        if (command == "part" && context.Positionals.Count >= 3 &&
            string.Equals(context.Positionals[1], "open", StringComparison.OrdinalIgnoreCase))
        {
            return PartOpen(context);
        }

        if (command == "component" && context.Positionals.Count >= 3 &&
            string.Equals(context.Positionals[1], "move", StringComparison.OrdinalIgnoreCase))
        {
            return ComponentMove(context);
        }

        if (command == "component" && context.Positionals.Count >= 3 &&
            string.Equals(context.Positionals[1], "pose", StringComparison.OrdinalIgnoreCase))
        {
            return ComponentPose(context);
        }

        if (command == "component" && context.Positionals.Count >= 2 &&
            string.Equals(context.Positionals[1], "list", StringComparison.OrdinalIgnoreCase))
        {
            return ComponentList(context);
        }

        return Fail("journal", "unsupported_command", "当前 journal 不支持该命令。");
    }

    private static Dictionary<string, object> Doctor()
    {
        Session session = Session.GetSession();
        Part workPart = session.Parts.Work;
        Part displayPart = session.Parts.Display;

        var data = new Dictionary<string, object>
        {
            { "nxFullVersion", session.GetEnvironmentVariableValue("NX_FULL_VERSION") },
            { "ugiiBaseDir", session.GetEnvironmentVariableValue("UGII_BASE_DIR") },
            { "workPart", PartSummary(workPart) },
            { "displayPart", PartSummary(displayPart) },
            { "apiConnected", true }
        };

        return Success("doctor", data, new[] { "已通过 NXOpen.Session.GetSession() 连接到真实 NX 会话。" });
    }

    private static Dictionary<string, object> SessionInfo()
    {
        Session session = Session.GetSession();
        Part workPart = session.Parts.Work;
        Part displayPart = session.Parts.Display;

        Component rootComponent = null;
        if (displayPart != null && displayPart.ComponentAssembly != null)
        {
            rootComponent = displayPart.ComponentAssembly.RootComponent;
        }

        var data = new Dictionary<string, object>
        {
            { "workPart", PartSummary(workPart) },
            { "displayPart", PartSummary(displayPart) },
            { "rootComponentName", rootComponent != null ? rootComponent.DisplayName : null },
            { "apiConnected", true }
        };

        return Success("session info", data, new[] { "已读取当前 NX 会话的工作部件和显示部件。" });
    }

    private static Dictionary<string, object> PartOpen(CliContext context)
    {
        string targetPath = context.Positionals[2];
        if (!File.Exists(targetPath))
        {
            return Fail("part open", "file_not_found", "目标文件不存在：" + targetPath);
        }

        Session session = Session.GetSession();
        PartLoadStatus loadStatus = null;
        BasePart opened = null;
        var logs = new List<string>();
        try
        {
            try
            {
                opened = session.Parts.OpenBase(targetPath, out loadStatus);
                logs.Add("已通过 NX Open 打开目标文件。");
            }
            catch (NXException ex)
            {
                if (ex.ErrorCode == 1020004)
                {
                    opened = session.Parts.FindObject(targetPath);
                    logs.Add("目标文件已在当前 NX 会话中打开，已复用现有对象。");
                }
                else
                {
                    throw;
                }
            }

            Part openedPart = opened as Part;
            if (openedPart != null)
            {
                PartLoadStatus displayStatus = null;
                session.Parts.SetDisplay(openedPart, false, true, out displayStatus);
                if (displayStatus != null) displayStatus.Dispose();
                logs.Add("已将目标文件设为当前显示部件。");
            }

            var data = new Dictionary<string, object>
            {
                { "targetPath", targetPath },
                { "openedPart", PartSummary(opened as Part) },
                { "apiConnected", true }
            };

            return Success("part open", data, logs.ToArray());
        }
        finally
        {
            if (loadStatus != null) loadStatus.Dispose();
        }
    }

    private static Dictionary<string, object> ComponentMove(CliContext context)
    {
        string componentName = context.Positionals[2];
        string projectPath = context.GetOption("project");
        if (string.IsNullOrEmpty(projectPath) || !File.Exists(projectPath))
        {
            return Fail("component move", "project_not_found", "目标装配文件不存在：" + projectPath);
        }

        double dx, dy, dz;
        if (!TryParseDouble(context.GetOption("dx"), out dx) ||
            !TryParseDouble(context.GetOption("dy"), out dy) ||
            !TryParseDouble(context.GetOption("dz"), out dz))
        {
            return Fail("component move", "invalid_offset", "dx/dy/dz 不是有效数字。");
        }

        Session session = Session.GetSession();
        PartLoadStatus loadStatus = null;
        BasePart opened = null;
        var logs = new List<string>();
        try
        {
            try
            {
                opened = session.Parts.OpenBase(projectPath, out loadStatus);
                logs.Add("已通过 NX Open 打开目标装配。");
            }
            catch (NXException ex)
            {
                if (ex.ErrorCode == 1020004)
                {
                    opened = session.Parts.FindObject(projectPath);
                    logs.Add("目标装配已在当前 NX 会话中打开，已复用现有对象。");
                }
                else
                {
                    throw;
                }
            }

            Part assyPart = opened as Part;
            if (assyPart == null)
            {
                return Fail("component move", "not_part", "目标文件不是可操作的 Part。");
            }

            PartLoadStatus displayStatus = null;
            session.Parts.SetDisplay(assyPart, false, true, out displayStatus);
            if (displayStatus != null) displayStatus.Dispose();

            Component root = GetRootComponent(assyPart);
            if (root == null)
            {
                return Fail("component move", "no_root_component", "当前显示部件没有 RootComponent，可能不是装配。");
            }

            Component target = FindComponentRecursive(root, componentName);
            if (target == null)
            {
                return Fail("component move", "component_not_found", "未在装配树中找到目标组件：" + componentName);
            }

            Point3d beforePosition;
            Matrix3x3 beforeOrientation;
            target.GetPosition(out beforePosition, out beforeOrientation);

            Vector3d translation = new Vector3d(dx, dy, dz);
            Matrix3x3 identity = IdentityMatrix();
            assyPart.ComponentAssembly.MoveComponent(target, translation, identity);

            Point3d afterPosition;
            Matrix3x3 afterOrientation;
            target.GetPosition(out afterPosition, out afterOrientation);

            logs.Add("已通过 NX Open ComponentAssembly.MoveComponent 执行真实组件移动。");

            var data = new Dictionary<string, object>
            {
                { "projectPath", projectPath },
                { "componentName", componentName },
                { "beforePosition", PointToDict(beforePosition) },
                { "afterPosition", PointToDict(afterPosition) },
                { "delta", new Dictionary<string, object> { { "dx", dx }, { "dy", dy }, { "dz", dz } } },
                { "apiConnected", true }
            };

            return Success("component move", data, logs.ToArray());
        }
        finally
        {
            if (loadStatus != null) loadStatus.Dispose();
        }
    }

    private static Dictionary<string, object> ComponentPose(CliContext context)
    {
        string componentName = context.Positionals[2];
        string projectPath = context.GetOption("project");
        if (string.IsNullOrEmpty(projectPath) || !File.Exists(projectPath))
        {
            return Fail("component pose", "project_not_found", "目标装配文件不存在：" + projectPath);
        }

        Session session = Session.GetSession();
        PartLoadStatus loadStatus = null;
        BasePart opened = null;
        var logs = new List<string>();
        try
        {
            Part assyPart = OpenAssemblyPart(session, projectPath, out opened, out loadStatus, logs);
            if (assyPart == null)
            {
                return Fail("component pose", "not_part", "目标文件不是可操作的 Part。");
            }

            Component root = GetRootComponent(assyPart);
            if (root == null)
            {
                return Fail("component pose", "no_root_component", "当前显示部件没有 RootComponent，可能不是装配。");
            }

            Component target = FindComponentRecursive(root, componentName);
            if (target == null)
            {
                return Fail("component pose", "component_not_found", "未在装配树中找到目标组件：" + componentName);
            }

            Point3d position;
            Matrix3x3 orientation;
            target.GetPosition(out position, out orientation);

            var data = new Dictionary<string, object>
            {
                { "projectPath", projectPath },
                { "componentName", componentName },
                { "componentDisplayName", target.DisplayName },
                { "position", PointToDict(position) },
                { "orientation", MatrixToDict(orientation) },
                { "apiConnected", true }
            };

            logs.Add("已通过 NX Open 读取组件位姿。");
            return Success("component pose", data, logs.ToArray());
        }
        finally
        {
            if (loadStatus != null) loadStatus.Dispose();
        }
    }

    private static Dictionary<string, object> ComponentList(CliContext context)
    {
        string projectPath = context.GetOption("project");
        if (string.IsNullOrEmpty(projectPath) || !File.Exists(projectPath))
        {
            return Fail("component list", "project_not_found", "目标装配文件不存在：" + projectPath);
        }

        string contains = context.GetOption("contains");
        int limit;
        if (!TryParseInt(context.GetOption("limit"), 200, out limit))
        {
            return Fail("component list", "invalid_limit", "limit 不是有效正整数。");
        }

        Session session = Session.GetSession();
        PartLoadStatus loadStatus = null;
        BasePart opened = null;
        var logs = new List<string>();
        try
        {
            Part assyPart = OpenAssemblyPart(session, projectPath, out opened, out loadStatus, logs);
            if (assyPart == null)
            {
                return Fail("component list", "not_part", "目标文件不是可操作的 Part。");
            }

            Component root = GetRootComponent(assyPart);
            if (root == null)
            {
                return Fail("component list", "no_root_component", "当前显示部件没有 RootComponent，可能不是装配。");
            }

            var rows = new List<object>();
            CollectComponents(root, root.DisplayName ?? root.Name, 0, contains, limit, rows);

            var data = new Dictionary<string, object>
            {
                { "projectPath", projectPath },
                { "contains", contains },
                { "limit", limit },
                { "count", rows.Count },
                { "components", rows.ToArray() },
                { "apiConnected", true }
            };

            logs.Add("已通过 NX Open 读取装配组件清单。");
            return Success("component list", data, logs.ToArray());
        }
        finally
        {
            if (loadStatus != null) loadStatus.Dispose();
        }
    }

    private static Component FindComponentRecursive(Component current, string targetName)
    {
        if (current == null) return null;

        if (string.Equals(current.Name, targetName, StringComparison.OrdinalIgnoreCase) ||
            string.Equals(current.DisplayName, targetName, StringComparison.OrdinalIgnoreCase))
        {
            return current;
        }

        Component[] children = current.GetChildren();
        for (int i = 0; i < children.Length; i++)
        {
            Component found = FindComponentRecursive(children[i], targetName);
            if (found != null)
            {
                return found;
            }
        }

        return null;
    }

    private static void CollectComponents(Component current, string path, int depth, string contains, int limit, List<object> rows)
    {
        if (current == null || rows.Count >= limit)
        {
            return;
        }

        string name = current.Name ?? string.Empty;
        string displayName = current.DisplayName ?? string.Empty;
        string haystack = (name + "\n" + displayName + "\n" + path).ToLowerInvariant();
        bool include = string.IsNullOrEmpty(contains) || haystack.Contains(contains.ToLowerInvariant());
        if (include)
        {
            rows.Add(new Dictionary<string, object>
            {
                { "depth", depth },
                { "name", name },
                { "displayName", displayName },
                { "path", path }
            });
        }

        Component[] children = current.GetChildren();
        for (int i = 0; i < children.Length && rows.Count < limit; i++)
        {
            Component child = children[i];
            string childName = !string.IsNullOrEmpty(child.DisplayName) ? child.DisplayName : child.Name;
            CollectComponents(child, path + "/" + childName, depth + 1, contains, limit, rows);
        }
    }

    private static Part OpenAssemblyPart(Session session, string projectPath, out BasePart opened, out PartLoadStatus loadStatus, List<string> logs)
    {
        loadStatus = null;
        opened = null;

        try
        {
            opened = session.Parts.OpenBase(projectPath, out loadStatus);
            logs.Add("已通过 NX Open 打开目标装配。");
        }
        catch (NXException ex)
        {
            if (ex.ErrorCode == 1020004)
            {
                opened = session.Parts.FindObject(projectPath);
                logs.Add("目标装配已在当前 NX 会话中打开，已复用现有对象。");
            }
            else
            {
                throw;
            }
        }

        Part assyPart = opened as Part;
        if (assyPart != null)
        {
            PartLoadStatus displayStatus = null;
            session.Parts.SetDisplay(assyPart, false, true, out displayStatus);
            if (displayStatus != null) displayStatus.Dispose();
        }

        return assyPart;
    }

    private static Component GetRootComponent(Part assyPart)
    {
        if (assyPart == null || assyPart.ComponentAssembly == null)
        {
            return null;
        }

        return assyPart.ComponentAssembly.RootComponent;
    }

    private static Matrix3x3 IdentityMatrix()
    {
        Matrix3x3 matrix = new Matrix3x3();
        matrix.Xx = 1.0; matrix.Xy = 0.0; matrix.Xz = 0.0;
        matrix.Yx = 0.0; matrix.Yy = 1.0; matrix.Yz = 0.0;
        matrix.Zx = 0.0; matrix.Zy = 0.0; matrix.Zz = 1.0;
        return matrix;
    }

    private static bool TryParseDouble(string raw, out double value)
    {
        if (string.IsNullOrEmpty(raw))
        {
            value = 0.0;
            return true;
        }

        return double.TryParse(raw, NumberStyles.Float | NumberStyles.AllowLeadingSign, CultureInfo.InvariantCulture, out value);
    }

    private static bool TryParseInt(string raw, int defaultValue, out int value)
    {
        if (string.IsNullOrEmpty(raw))
        {
            value = defaultValue;
            return true;
        }

        return int.TryParse(raw, NumberStyles.Integer, CultureInfo.InvariantCulture, out value) && value > 0;
    }

    private static Dictionary<string, object> PartSummary(Part part)
    {
        if (part == null)
        {
            return null;
        }

        return new Dictionary<string, object>
        {
            { "name", part.Name },
            { "fullPath", part.FullPath },
            { "leaf", part.Leaf },
            { "isModified", part.IsModified }
        };
    }

    private static Dictionary<string, object> PointToDict(Point3d point)
    {
        return new Dictionary<string, object>
        {
            { "x", point.X },
            { "y", point.Y },
            { "z", point.Z }
        };
    }

    private static Dictionary<string, object> MatrixToDict(Matrix3x3 matrix)
    {
        return new Dictionary<string, object>
        {
            { "xx", matrix.Xx }, { "xy", matrix.Xy }, { "xz", matrix.Xz },
            { "yx", matrix.Yx }, { "yy", matrix.Yy }, { "yz", matrix.Yz },
            { "zx", matrix.Zx }, { "zy", matrix.Zy }, { "zz", matrix.Zz }
        };
    }

    private static Dictionary<string, object> Success(string command, object data, string[] logs)
    {
        return new Dictionary<string, object>
        {
            { "Ok", true },
            { "Command", command },
            { "Data", data },
            { "Warnings", new string[0] },
            { "Logs", logs },
            { "Error", null }
        };
    }

    private static Dictionary<string, object> Fail(string command, string code, string message)
    {
        return new Dictionary<string, object>
        {
            { "Ok", false },
            { "Command", command },
            { "Data", null },
            { "Warnings", new string[0] },
            { "Logs", new string[0] },
            { "Error", new Dictionary<string, object>
                {
                    { "Code", code },
                    { "Message", message }
                }
            }
        };
    }

    private static void EmitResult(string outPath, string json)
    {
        if (!string.IsNullOrEmpty(outPath))
        {
            File.WriteAllText(outPath, json);
        }
        else
        {
            Console.WriteLine(json);
        }
    }

    public static int GetUnloadOption(string dummy)
    {
        return (int)Session.LibraryUnloadOption.Immediately;
    }

    private static string SerializeJson(object value)
    {
        if (value == null)
        {
            return "null";
        }

        if (value is string)
        {
            return Quote((string)value);
        }

        if (value is bool)
        {
            return (bool)value ? "true" : "false";
        }

        if (value is double || value is float || value is decimal)
        {
            return Convert.ToString(value, CultureInfo.InvariantCulture);
        }

        if (value is int || value is long || value is short || value is byte)
        {
            return Convert.ToString(value, CultureInfo.InvariantCulture);
        }

        var dict = value as IDictionary<string, object>;
        if (dict != null)
        {
            var builder = new StringBuilder();
            builder.Append("{");
            bool first = true;
            foreach (var pair in dict)
            {
                if (!first) builder.Append(",");
                first = false;
                builder.Append(Quote(pair.Key));
                builder.Append(":");
                builder.Append(SerializeJson(pair.Value));
            }
            builder.Append("}");
            return builder.ToString();
        }

        var stringArray = value as string[];
        if (stringArray != null)
        {
            var builder = new StringBuilder();
            builder.Append("[");
            for (int i = 0; i < stringArray.Length; i++)
            {
                if (i > 0) builder.Append(",");
                builder.Append(Quote(stringArray[i]));
            }
            builder.Append("]");
            return builder.ToString();
        }

        var objectArray = value as object[];
        if (objectArray != null)
        {
            var builder = new StringBuilder();
            builder.Append("[");
            for (int i = 0; i < objectArray.Length; i++)
            {
                if (i > 0) builder.Append(",");
                builder.Append(SerializeJson(objectArray[i]));
            }
            builder.Append("]");
            return builder.ToString();
        }

        return Quote(Convert.ToString(value, CultureInfo.InvariantCulture));
    }

    private static string Quote(string value)
    {
        if (value == null)
        {
            return "null";
        }

        return "\"" + value
            .Replace("\\", "\\\\")
            .Replace("\"", "\\\"")
            .Replace("\r", "\\r")
            .Replace("\n", "\\n")
            .Replace("\t", "\\t") + "\"";
    }
}
