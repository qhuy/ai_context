using System.Reflection;
using System.Runtime.CompilerServices;
using System.Text.RegularExpressions;
using Api.Platform.Configuration;
using Api.Platform.Web;
using ArchUnitNET.Domain;
using ArchUnitNET.Loader;
using Microsoft.CodeAnalysis;
using Microsoft.CodeAnalysis.CSharp;
using Microsoft.CodeAnalysis.CSharp.Syntax;
using Microsoft.CodeAnalysis.Operations;
using Microsoft.Extensions.DependencyInjection;

namespace Api.Tests.Architecture;

/// <summary>
/// Static checks of the back, run by `make lint` and failing in CI (ARC-2,
/// ARC-3, SEC-2): the boundaries of the layers and modules read from the
/// compiled code by ArchUnitNET, the absence of mutable static state, every
/// port wired at the composition root, the routes equal to the contract, and
/// no SQL text built at run time. tests/unit/test-starter-dotnet-api.sh plants
/// a violation of each and expects these checks to fail.
/// </summary>
public sealed partial class ArchitectureTests
{
    private static readonly ArchUnitNET.Domain.Architecture Compiled = new ArchLoader().LoadAssemblies(typeof(Program).Assembly).Build();

    [Fact]
    public void ModulesReachOthersOnlyThroughTheirSharedContract() => AssertNone(Violations(
        source => ModuleOf(source) is not null,
        (source, target) => ModuleOf(target) is { } other && other != ModuleOf(source) && !InNamespace(target, $"Api.Modules.{other}.Applications.Shared")),
        "a module reaches another one only through its Applications/Shared contract");

    [Fact]
    public void DomainsDependOnNothingElse() => AssertNone(Violations(
        source => LayerOf(source) == "Domains",
        (source, target) => !(InNamespace(target, $"Api.Modules.{ModuleOf(source)}.Domains") || InNamespace(target, "Api.SharedKernel") || IsSystem(target))),
        "Domains depend on their module's domain and the shared kernel only");

    [Fact]
    public void UseCasesIgnoreHttpAndStorage() => AssertNone(Violations(
        source => LayerOf(source) is "Domains" or "Applications.UseCases" or "Applications.Ports" or "Applications.Policies" or "Applications.Exceptions",
        (_, target) => InNamespace(target, "Microsoft.AspNetCore") || InNamespace(target, "Npgsql") || InNamespace(target, "Dapper")
            || LayerOf(target) is "Infrastructures" or "Applications.Presentation"),
        "use cases, ports and policies know neither HTTP nor storage");

    [Fact]
    public void PresentationIgnoresStorage() => AssertNone(Violations(
        source => LayerOf(source) == "Applications.Presentation",
        (_, target) => InNamespace(target, "Npgsql") || InNamespace(target, "Dapper") || LayerOf(target) is "Infrastructures"),
        "the presentation calls use cases, never the storage");

    [Fact]
    public void InfrastructuresHoldNoHttpNorUseCase() => AssertNone(Violations(
        source => LayerOf(source) == "Infrastructures",
        (_, target) => InNamespace(target, "Microsoft.AspNetCore") || LayerOf(target) is "Applications.Presentation" or "Applications.UseCases"),
        "infrastructures implement ports, without HTTP nor use case");

    [Fact]
    public void PlatformAndAuthIgnoreModules() => AssertNone(Violations(
        source => InNamespace(source, "Api.Platform") || InNamespace(source, "Api.Auth") || InNamespace(source, "Api.SharedKernel"),
        (source, target) => InNamespace(target, "Api.Modules") || (InNamespace(source, "Api.SharedKernel") && !InNamespace(target, "Api.SharedKernel") && !IsSystem(target))),
        "transverse bricks never depend on a module; the shared kernel depends on nothing");

    /// <summary>ARC-3: no mutable global; the state of the back lives in the database or in objects built by Program.</summary>
    [Fact]
    public void NoMutableStaticState()
    {
        var violations = new List<string>();
        foreach (var type in typeof(Program).Assembly.GetTypes().Where(t => !t.IsDefined(typeof(CompilerGeneratedAttribute), true) && t.Namespace?.StartsWith("Api", StringComparison.Ordinal) == true))
        {
            const BindingFlags flags = BindingFlags.Static | BindingFlags.Public | BindingFlags.NonPublic | BindingFlags.DeclaredOnly;
            violations.AddRange(type.GetFields(flags).Where(f => !f.IsInitOnly && !f.IsLiteral).Select(f => $"{type.FullName}.{f.Name} is a mutable static field"));
            violations.AddRange(type.GetFields(flags).Where(f => f.IsInitOnly && !type.ContainsGenericParameters && IsMutableCollection(f.GetValue(null)))
                .Select(f => $"{type.FullName}.{f.Name} is a static collection that can be changed"));
            violations.AddRange(type.GetProperties(flags).Where(p => p.SetMethod is not null).Select(p => $"{type.FullName}.{p.Name} is a static property with a setter"));
        }

        AssertNone(violations, "no mutable static state");
    }

    /// <summary>ARC-3: every port, shared contract and handler is wired at the composition root (Program.cs).</summary>
    [Fact]
    public async Task EveryPortIsWired()
    {
        var app = Program.Build(DummyConfig(), TimeProvider.System);
        await using var _ = app;
        using var scope = app.Services.CreateScope();
        var wanted = typeof(Program).Assembly.GetTypes().Where(t =>
            (t.IsInterface && (LayerOfName(t.Namespace) is "Applications.Ports" or "Applications.Shared" || t.Namespace == "Api.Auth"))
            || (t.IsClass && !t.IsAbstract && t.Name.EndsWith("Handler", StringComparison.Ordinal) && LayerOfName(t.Namespace) is "Applications.Presentation" or "Applications.UseCases"));
        var missing = wanted.Where(t => scope.ServiceProvider.GetService(t) is null).Select(t => t.FullName + " is not registered in Program.cs").ToList();
        AssertNone(missing, "every port and handler is wired at the composition root");
    }

    /// <summary>ARC-3, AUT-2: the single entry point serves exactly the operations of the contract, each with its access rule.</summary>
    [Fact]
    public async Task SingleEntryPointWiresTheContract()
    {
        var app = Program.Build(DummyConfig(), TimeProvider.System);
        await using var _ = app;
        var routes = app.Services.GetRequiredService<RouteTable>().Routes;
        var served = routes.Select(r => r.Method + " " + r.Pattern).Order(StringComparer.Ordinal).ToList();
        Assert.Equal(ContractOperations(), served);
        var declared = ContractAccess(File.ReadLines(Path.Combine(SourcesRoot(), "openapi.yaml")));
        foreach (var route in routes)
        {
            var role = declared[route.Method + " " + route.Pattern];
            Assert.True(route.Access.IsPublic == (role.Length == 0) && route.Access.Role == role, $"{route.Method} {route.Pattern}: access rule differs from the contract (expected {(role.Length == 0 ? "public" : "role " + role)})");
        }
    }

    /// <summary>The access rule of each operation comes from the contract: its own security, or the default one.</summary>
    [Fact]
    public void ContractAccessReadsEachOperation()
    {
        string[] contract =
        [
            "security:",
            "  - bearerAuth: [user]",
            "  - sessionCookie: [user]",
            "paths:",
            "  /v1/reports:",
            "    get:",
            "      security:",
            "        - bearerAuth: [admin]",
            "        - sessionCookie: [admin]",
            "      responses: {}",
            "    post:",
            "      responses: {}",
            "  \"/v1/status\":",
            "    get:",
            "      security: []",
            "components:",
            "  securitySchemes: {}",
        ];
        var access = ContractAccess(contract);
        Assert.Equal("admin", access["GET /v1/reports"]);
        Assert.Equal("user", access["POST /v1/reports"]);
        Assert.Equal(string.Empty, access["GET /v1/status"]);
        Assert.Equal(3, access.Count);
    }

    /// <summary>
    /// SEC-2: data access is always parameterised. The SQL text given to Dapper
    /// or Npgsql must be a compile-time constant; the only exception is the text
    /// of the migrator, whose scripts are embedded in the assembly at build time.
    /// </summary>
    [Fact]
    public void NoSqlBuiltByConcatenation()
    {
        var (root, trees, compilation) = CompileSources();
        var violations = new List<string>();
        foreach (var tree in trees)
        {
            var model = compilation.GetSemanticModel(tree);
            foreach (var node in tree.GetRoot().DescendantNodes())
            {
                // Every string parameter through which Dapper or Npgsql receives SQL,
                // whatever its position, named or not; and assignments of CommandText.
                IEnumerable<IArgumentOperation> arguments = model.GetOperation(node) switch
                {
                    IObjectCreationOperation creation when IsDriver(creation.Constructor) => creation.Arguments,
                    IInvocationOperation call when IsDriver(call.TargetMethod) => call.Arguments,
                    _ => [],
                };
                var texts = arguments.Where(a => a.Parameter?.Type.SpecialType == SpecialType.System_String && SqlParameters.Contains(a.Parameter.Name)).Select(a => a.Value).ToList();
                if (model.GetOperation(node) is ISimpleAssignmentOperation { Target: IPropertyReferenceOperation { Property.Name: "CommandText" } } assignment)
                {
                    texts.Add(assignment.Value);
                }

                foreach (var sql in texts.Where(t => !t.ConstantValue.HasValue && !IsEmbeddedScript(t, tree)))
                {
                    var line = tree.GetLineSpan(sql.Syntax.Span).StartLinePosition.Line + 1;
                    violations.Add($"{Path.GetRelativePath(root, tree.FilePath)}:{line}: SQL text that is not a constant: {sql.Syntax}");
                }
            }
        }

        AssertNone(violations, "every SQL text is a constant (parameters carry the values)");
    }

    /// <summary>
    /// ASVS V3.2.2, V3.2.4, V6.3.1: every secret value (session, CSRF token, state,
    /// nonce, PKCE verifier) comes from WebSessions.RandomToken, which draws from
    /// RandomNumberGenerator; nothing uses System.Random; each draw has at least
    /// 128 bits. Unicity and length alone would accept a predictable counter.
    /// </summary>
    [Fact]
    public void RandomValuesComeOnlyFromTheCryptographicGenerator()
    {
        var (root, trees, compilation) = CompileSources();
        var violations = new List<string>();
        var drawsFromTheGenerator = false;
        foreach (var tree in trees)
        {
            var model = compilation.GetSemanticModel(tree);
            foreach (var node in tree.GetRoot().DescendantNodes())
            {
                var where = $"{Path.GetRelativePath(root, tree.FilePath)}:{tree.GetLineSpan(node.Span).StartLinePosition.Line + 1}";
                var symbol = model.GetSymbolInfo(node).Symbol;
                if ((symbol as ITypeSymbol ?? symbol?.ContainingType)?.ToDisplayString() == "System.Random")
                {
                    violations.Add($"{where}: System.Random is predictable: {node}");
                }

                if (model.GetOperation(node) is not IInvocationOperation call)
                {
                    continue;
                }

                var method = call.TargetMethod;
                if (method.Name == "RandomToken" && method.ContainingType.Name == "WebSessions"
                    && call.Arguments.FirstOrDefault()?.Value.ConstantValue is not { HasValue: true, Value: >= 16 })
                {
                    violations.Add($"{where}: a secret value of less than 128 bits, or of a size not known at build time: {node}");
                }

                if (method.ContainingType.ToDisplayString() == "System.Security.Cryptography.RandomNumberGenerator" && method.Name == "GetBytes"
                    && node.Ancestors().OfType<MethodDeclarationSyntax>().FirstOrDefault()?.Identifier.Text == "RandomToken")
                {
                    drawsFromTheGenerator = true;
                }
            }
        }

        if (!drawsFromTheGenerator)
        {
            violations.Add("Auth/WebSessions.cs: RandomToken does not draw from RandomNumberGenerator.GetBytes");
        }

        AssertNone(violations, "secret values come from the cryptographic generator, 128 bits at least");
    }

    /// <summary>
    /// CQRS (tech-dotnet.md): a query reads a DTO and never loads an aggregate. The
    /// result of every <c>*UseCaseQuery</c> holds no type of a Domains namespace.
    /// </summary>
    [Fact]
    public void QueriesReadDtosNotAggregates()
    {
        var types = typeof(Program).Assembly.GetTypes();
        var queries = types.Where(t => t.Name.EndsWith("UseCaseQuery", StringComparison.Ordinal)).ToList(); // none left after make remove-example
        var violations = new List<string>();
        foreach (var query in queries)
        {
            var name = query.FullName![..^"Query".Length] + "Result";
            var result = types.SingleOrDefault(t => t.FullName == name);
            if (result is null)
            {
                violations.Add($"{query.FullName}: no {name}");
                continue;
            }

            violations.AddRange(result.GetProperties().Where(p => Mentions(p.PropertyType).Any(t => t.Namespace?.Contains(".Domains", StringComparison.Ordinal) == true))
                .Select(p => $"{result.FullName}.{p.Name}: a query returns a domain type ({p.PropertyType.Name})"));
        }

        AssertNone(violations, "queries read DTOs, never aggregates");

        static IEnumerable<System.Type> Mentions(System.Type type) =>
            new[] { type }.Concat(type.IsGenericType ? type.GetGenericArguments().SelectMany(t => Mentions(t)) : []).Concat(type.HasElementType ? Mentions(type.GetElementType()!) : []);
    }

    /// <summary>The sources of the back, compiled for a semantic analysis.</summary>
    private static (string Root, List<SyntaxTree> Trees, CSharpCompilation Compilation) CompileSources()
    {
        var root = SourcesRoot();
        var files = Directory.EnumerateFiles(Path.Combine(root, "src", "Api"), "*.cs", SearchOption.AllDirectories)
            .Where(f => !f.Contains($"{Path.DirectorySeparatorChar}obj{Path.DirectorySeparatorChar}", StringComparison.Ordinal)
                && !f.Contains($"{Path.DirectorySeparatorChar}bin{Path.DirectorySeparatorChar}", StringComparison.Ordinal)).ToList();
        var trees = files.Select(f => CSharpSyntaxTree.ParseText(File.ReadAllText(f), new CSharpParseOptions(LanguageVersion.Preview), f)).ToList();
        trees.Add(CSharpSyntaxTree.ParseText(ImplicitUsings, new CSharpParseOptions(LanguageVersion.Preview), "GlobalUsings.cs"));
        var compilation = CSharpCompilation.Create("Api", trees, References(), new CSharpCompilationOptions(OutputKind.DynamicallyLinkedLibrary, nullableContextOptions: NullableContextOptions.Enable));
        var errors = compilation.GetDiagnostics().Where(d => d.Severity == DiagnosticSeverity.Error && d.Id != "CS8795").Select(d => d.ToString()).ToList();
        Assert.True(errors.Count == 0, "the sources must compile for the analysis: " + string.Join("\n", errors.Take(10)));
        return (root, trees, compilation);
    }

    private const string ImplicitUsings = """
        global using System;
        global using System.Collections.Generic;
        global using System.IO;
        global using System.Linq;
        global using System.Net.Http;
        global using System.Net.Http.Json;
        global using System.Threading;
        global using System.Threading.Tasks;
        global using Microsoft.AspNetCore.Builder;
        global using Microsoft.AspNetCore.Hosting;
        global using Microsoft.AspNetCore.Http;
        global using Microsoft.AspNetCore.Routing;
        global using Microsoft.Extensions.Configuration;
        global using Microsoft.Extensions.DependencyInjection;
        global using Microsoft.Extensions.Hosting;
        global using Microsoft.Extensions.Logging;
        """;

    internal static AppConfig DummyConfig() => AppConfig.Load(name => name switch
    {
        "DATABASE_URL" => "postgres://app:x@127.0.0.1:1/app?connect_timeout=1",
        "OIDC_ISSUER" => "http://127.0.0.1:1/issuer",
        "OIDC_AUDIENCE" => "app-api",
        "OIDC_CLIENT_ID" => "app",
        "PORT" => "1",
        _ => null,
    });

    /// <summary>The directory of apps/api (the one holding Api.slnx).</summary>
    internal static string SourcesRoot()
    {
        for (var dir = new DirectoryInfo(AppContext.BaseDirectory); dir is not null; dir = dir.Parent)
        {
            if (File.Exists(Path.Combine(dir.FullName, "Api.slnx")))
            {
                return dir.FullName;
            }
        }

        throw new InvalidOperationException("Api.slnx not found above " + AppContext.BaseDirectory);
    }

    /// <summary>The operations of apps/api/openapi.yaml, "METHOD /path", read from its paths section.</summary>
    internal static List<string> ContractOperations()
    {
        var operations = new List<string>();
        string? path = null;
        foreach (var line in File.ReadLines(Path.Combine(SourcesRoot(), "openapi.yaml")).SkipWhile(l => l != "paths:").Skip(1).TakeWhile(l => l.Length == 0 || l.StartsWith(' ')))
        {
            if (PathLine().Match(line) is { Success: true } p)
            {
                path = p.Groups[1].Value;
            }
            else if (MethodLine().Match(line) is { Success: true } m && path is not null)
            {
                operations.Add(m.Groups[1].Value.ToUpperInvariant() + " " + path);
            }
        }

        operations.Sort(StringComparer.Ordinal);
        return operations;
    }

    /// <summary>
    /// "METHOD /path" → the role its security requirement names (the first one),
    /// or "" for a public operation (security: []); without its own security, the default one.
    /// </summary>
    internal static Dictionary<string, string> ContractAccess(IEnumerable<string> contract)
    {
        var lines = contract.ToList();
        static string? RoleOf(List<string> block) =>
            block.Select(l => RoleLine().Match(l)).FirstOrDefault(m => m.Success)?.Groups[1].Value;
        var start = lines.IndexOf("security:");
        var fallback = start < 0 ? null : RoleOf([.. lines.Skip(start + 1).TakeWhile(l => l.StartsWith("  - ", StringComparison.Ordinal))]);
        var access = new Dictionary<string, string>(StringComparer.Ordinal);
        string? path = null;
        string? operation = null;
        var inPaths = false;
        for (var i = 0; i < lines.Count; i++)
        {
            var line = lines[i];
            if (!line.StartsWith(' ') && line.Length > 0)
            {
                inPaths = line == "paths:";
                continue;
            }

            if (!inPaths)
            {
                continue;
            }

            if (PathLine().Match(line) is { Success: true } p)
            {
                path = p.Groups[1].Value;
            }
            else if (MethodLine().Match(line) is { Success: true } m && path is not null)
            {
                operation = m.Groups[1].Value.ToUpperInvariant() + " " + path;
                access[operation] = fallback ?? throw new InvalidOperationException(operation + ": no security requirement, and no default one");
            }
            else if (operation is not null && line.TrimEnd() == "      security: []")
            {
                access[operation] = string.Empty;
            }
            else if (operation is not null && line.TrimEnd() == "      security:")
            {
                access[operation] = RoleOf([.. lines.Skip(i + 1).TakeWhile(l => l.StartsWith("        - ", StringComparison.Ordinal))])
                    ?? throw new InvalidOperationException(operation + ": a security requirement without role");
            }
        }

        return access;
    }

    [GeneratedRegex(@"^\s*- \w+: \[\s*([\w:.-]+)")]
    private static partial Regex RoleLine();

    [GeneratedRegex(@"^  ['""]?(/[^'"":]*)['""]?:\s*$")]
    private static partial Regex PathLine();

    [GeneratedRegex(@"^    (get|post|put|patch|delete):\s*$")]
    private static partial Regex MethodLine();

    private static readonly string[] SqlParameters = ["sql", "commandText", "cmdText", "copyFromCommand", "copyToCommand"];

    private static bool IsDriver(IMethodSymbol? method) =>
        method?.ContainingNamespace?.ToDisplayString() is { } ns && (ns == "Dapper" || ns == "Npgsql" || ns.StartsWith("Npgsql.", StringComparison.Ordinal));

    /// <summary>
    /// The only exception: the parameter sql of Migrator.ExecuteAsync, whose
    /// callers give it a constant or a script of Migrator.Scripts(), embedded at build time.
    /// </summary>
    private static bool IsEmbeddedScript(IOperation sql, SyntaxTree tree)
    {
        if (!tree.FilePath.EndsWith(Path.Combine("Database", "Migrator.cs"), StringComparison.Ordinal)
            || sql is not IParameterReferenceOperation { Parameter: { Name: "sql", ContainingSymbol.Name: "ExecuteAsync" } })
        {
            return false;
        }

        var constants = tree.GetRoot().DescendantNodes().OfType<VariableDeclaratorSyntax>()
            .Where(v => v.Parent?.Parent is FieldDeclarationSyntax field && field.Modifiers.Any(SyntaxKind.ConstKeyword)).Select(v => v.Identifier.ValueText).ToHashSet(StringComparer.Ordinal);
        return tree.GetRoot().DescendantNodes().OfType<InvocationExpressionSyntax>().Where(c => c.Expression is IdentifierNameSyntax { Identifier.ValueText: "ExecuteAsync" })
            .All(c => c.ArgumentList.Arguments[2].Expression is IdentifierNameSyntax name
                && (constants.Contains(name.Identifier.ValueText)
                    || (name.Identifier.ValueText == "sql" && c.Ancestors().OfType<ForEachVariableStatementSyntax>().FirstOrDefault()?.Expression.ToString().StartsWith("Scripts()", StringComparison.Ordinal) == true)));
    }

    private static List<MetadataReference> References()
    {
        foreach (var name in typeof(Program).Assembly.GetReferencedAssemblies())
        {
            _ = System.Reflection.Assembly.Load(name);
        }

        var paths = ((string)AppContext.GetData("TRUSTED_PLATFORM_ASSEMBLIES")!).Split(Path.PathSeparator)
            .Concat(AppDomain.CurrentDomain.GetAssemblies().Where(a => !a.IsDynamic && a.Location.Length > 0).Select(a => a.Location))
            .Where(p => !Path.GetFileNameWithoutExtension(p).Equals("Api", StringComparison.Ordinal))
            .Distinct(StringComparer.Ordinal);
        return [.. paths.Select(p => MetadataReference.CreateFromFile(p))];
    }

    private static List<string> Violations(Func<IType, bool> source, Func<IType, IType, bool> forbidden) =>
        [.. Compiled.Types.Where(source).SelectMany(t => t.Dependencies.Select(d => d.Target).Where(target => target.FullName != t.FullName && forbidden(t, target))
            .Select(target => $"{t.FullName} depends on {target.FullName}")).Distinct(StringComparer.Ordinal)];

    private static void AssertNone(List<string> violations, string rule) =>
        Assert.True(violations.Count == 0, rule + ":\n" + string.Join("\n", violations.Order(StringComparer.Ordinal)));

    private static bool IsMutableCollection(object? value) =>
        value is Array { Length: > 0 } || (value is System.Collections.IDictionary or System.Collections.IList
            && value.GetType().Namespace is "System.Collections.Generic" or "System.Collections.Concurrent" or "System.Collections")
        || value?.GetType().Name is "HashSet`1" or "ConcurrentDictionary`2" or "ConcurrentQueue`1" or "ConcurrentBag`1";

    private static bool InNamespace(IType type, string ns) => InNamespaceName(type.Namespace.FullName, ns);

    private static bool InNamespaceName(string? actual, string ns) => actual == ns || actual?.StartsWith(ns + ".", StringComparison.Ordinal) == true;

    // Coverlet.Core.Instrumentation: the tracker that coverage adds to every type under `make test`.
    private static bool IsSystem(IType type) => type.Namespace.FullName.Length == 0 || type.FullName.StartsWith("System", StringComparison.Ordinal)
        || type.FullName.StartsWith("Coverlet.Core.Instrumentation.", StringComparison.Ordinal);

    private static string? ModuleOf(IType type)
    {
        var parts = type.Namespace.FullName.Split('.');
        return parts.Length >= 3 && parts[0] == "Api" && parts[1] == "Modules" ? parts[2] : null;
    }

    private static string? LayerOf(IType type) => LayerOfName(type.Namespace.FullName);

    private static string? LayerOfName(string? ns)
    {
        var parts = ns?.Split('.') ?? [];
        if (parts.Length < 4 || parts[0] != "Api" || parts[1] != "Modules")
        {
            return null;
        }

        return parts[3] == "Applications" && parts.Length >= 5 ? "Applications." + parts[4] : parts[3];
    }
}
