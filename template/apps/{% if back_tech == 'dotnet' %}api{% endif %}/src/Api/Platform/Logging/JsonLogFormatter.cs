using System.Collections;
using System.Globalization;
using System.Text;
using System.Text.Json;
using Microsoft.Extensions.Logging.Abstractions;
using Microsoft.Extensions.Logging.Console;
using Microsoft.Extensions.Options;

namespace Api.Platform.Logging;

/// <summary>
/// The structured logs of the back: JSON, one event per line, on the standard
/// output. Fields: time, level, msg, the attributes of the event, and the
/// request_id of the request that wrote it. Never a token nor a personal value:
/// the events of the back carry neither, framework logs stay at warning.
/// </summary>
public sealed class JsonLogFormatter : ConsoleFormatter
{
    /// <summary>Name of the formatter.</summary>
    public const string FormatterName = "api-json";

    /// <summary>Initializes a new instance of the <see cref="JsonLogFormatter"/> class.</summary>
    public JsonLogFormatter(IOptionsMonitor<ConsoleFormatterOptions> options)
        : base(FormatterName)
    {
        ArgumentNullException.ThrowIfNull(options);
    }

    /// <inheritdoc/>
    public override void Write<TState>(in LogEntry<TState> logEntry, IExternalScopeProvider? scopeProvider, TextWriter textWriter)
    {
        ArgumentNullException.ThrowIfNull(textWriter);
        var message = logEntry.State is LogEvent e ? e.Message : logEntry.Formatter(logEntry.State, logEntry.Exception);
        textWriter.Write(Format(DateTimeOffset.UtcNow, logEntry.LogLevel, message, logEntry.State as IEnumerable<KeyValuePair<string, object?>>, logEntry.Exception, scopeProvider));
        textWriter.Write('\n');
    }

    /// <summary>One JSON line, without its end of line.</summary>
    public static string Format(DateTimeOffset time, LogLevel level, string message, IEnumerable<KeyValuePair<string, object?>>? attributes, Exception? exception, IExternalScopeProvider? scopes)
    {
        using var stream = new MemoryStream();
        using (var json = new Utf8JsonWriter(stream))
        {
            json.WriteStartObject();
            json.WriteString("time", time.UtcDateTime.ToString("yyyy-MM-dd'T'HH:mm:ss.fff'Z'", CultureInfo.InvariantCulture));
            json.WriteString("level", level switch
            {
                LogLevel.Trace or LogLevel.Debug => "DEBUG",
                LogLevel.Information => "INFO",
                LogLevel.Warning => "WARN",
                _ => "ERROR",
            });
            json.WriteString("msg", message);
            var written = new HashSet<string>(StringComparer.Ordinal) { "time", "level", "msg" };
            foreach (var (key, value) in attributes ?? [])
            {
                if (key == "{OriginalFormat}" || !written.Add(key))
                {
                    continue;
                }

                json.WritePropertyName(key);
                WriteValue(json, value);
            }

            if (exception is not null && written.Add("error"))
            {
                json.WriteString("error", exception.GetType().Name + ": " + exception.Message);
            }

            scopes?.ForEachScope(
                (scope, w) =>
                {
                    if (scope is RequestScope request && written.Add("request_id"))
                    {
                        w.WriteString("request_id", request.RequestId);
                    }
                },
                json);
            json.WriteEndObject();
        }

        return Encoding.UTF8.GetString(stream.ToArray());
    }

    private static void WriteValue(Utf8JsonWriter json, object? value)
    {
        switch (value)
        {
            case null: json.WriteNullValue(); break;
            case string s: json.WriteStringValue(s); break;
            case bool b: json.WriteBooleanValue(b); break;
            case int i: json.WriteNumberValue(i); break;
            case long l: json.WriteNumberValue(l); break;
            case double d: json.WriteNumberValue(d); break;
            case IEnumerable<string> list:
                json.WriteStartArray();
                foreach (var item in list)
                {
                    json.WriteStringValue(item);
                }

                json.WriteEndArray();
                break;
            case IEnumerable and not string: json.WriteStringValue("(list)"); break;
            default: json.WriteStringValue(Convert.ToString(value, CultureInfo.InvariantCulture)); break;
        }
    }
}

/// <summary>The scope opened for each request: its id is added to every event written during it.</summary>
/// <param name="RequestId">The request id.</param>
public sealed record RequestScope(string RequestId);

/// <summary>An event of the back: a fixed message and its attributes.</summary>
public sealed class LogEvent(string message, IReadOnlyList<KeyValuePair<string, object?>> attributes) : IReadOnlyList<KeyValuePair<string, object?>>
{
    /// <summary>Gets the message.</summary>
    public string Message { get; } = message;

    /// <inheritdoc/>
    public int Count => attributes.Count;

    /// <inheritdoc/>
    public KeyValuePair<string, object?> this[int index] => attributes[index];

    /// <inheritdoc/>
    public IEnumerator<KeyValuePair<string, object?>> GetEnumerator() => attributes.GetEnumerator();

    /// <inheritdoc/>
    IEnumerator IEnumerable.GetEnumerator() => GetEnumerator();

    /// <inheritdoc/>
    public override string ToString() => Message;
}

/// <summary>Writes the events of the back.</summary>
public static class Log
{
    /// <summary>Writes one event at <paramref name="level"/>.</summary>
    public static void Event(ILogger logger, LogLevel level, string message, params (string Key, object? Value)[] attributes)
    {
        ArgumentNullException.ThrowIfNull(logger);
        ArgumentNullException.ThrowIfNull(attributes);
        if (!logger.IsEnabled(level))
        {
            return;
        }

        var state = new LogEvent(message, [.. attributes.Select(a => new KeyValuePair<string, object?>(a.Key, a.Value))]);
        logger.Log(level, default, state, null, static (s, _) => s.Message);
    }

    /// <summary>Writes one event with the failure that caused it.</summary>
    public static void Failure(ILogger logger, LogLevel level, string message, Exception error)
    {
        ArgumentNullException.ThrowIfNull(logger);
        if (!logger.IsEnabled(level))
        {
            return;
        }

        logger.Log(level, default, new LogEvent(message, []), error, static (s, _) => s.Message);
    }

    /// <summary>The minimum level of LOG_LEVEL (debug, info, warn, error).</summary>
    public static LogLevel Level(string name) => name switch
    {
        "debug" => LogLevel.Debug,
        "warn" => LogLevel.Warning,
        "error" => LogLevel.Error,
        _ => LogLevel.Information,
    };

    /// <summary>A logger for code that runs before the host exists (configuration errors, migrate).</summary>
    public static ILogger Standalone(TextWriter output, string level) => new StandaloneLogger(output, Level(level));

    private sealed class StandaloneLogger(TextWriter output, LogLevel minimum) : ILogger
    {
        public IDisposable? BeginScope<TState>(TState state)
            where TState : notnull => NullLogger.Instance.BeginScope(state);

        public bool IsEnabled(LogLevel logLevel) => logLevel >= minimum;

        public void Log<TState>(LogLevel logLevel, EventId eventId, TState state, Exception? exception, Func<TState, Exception?, string> formatter)
        {
            if (!IsEnabled(logLevel))
            {
                return;
            }

            var message = state is LogEvent e ? e.Message : formatter(state, exception);
            output.Write(JsonLogFormatter.Format(DateTimeOffset.UtcNow, logLevel, message, state as IEnumerable<KeyValuePair<string, object?>>, exception, null) + "\n");
            output.Flush();
        }
    }
}
