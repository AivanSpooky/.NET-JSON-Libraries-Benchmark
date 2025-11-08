using Microsoft.AspNetCore.Mvc;
using Prometheus;
using Serilog;
using System.Diagnostics;
using System.Text.Json;
using System.Text.Json.Nodes;
using SerilogTimings;
using ILogger = Serilog.ILogger;

[ApiController]
[Route("api/[controller]")]
public class JsonController : ControllerBase
{
    private readonly ILogger _logger = Log.Logger;
    private static readonly Histogram SerDuration = Metrics.CreateHistogram("json_serialization_duration_seconds", "Serialization duration");
    private static readonly Histogram DeserDuration = Metrics.CreateHistogram("json_deserialization_duration_seconds", "Deserialization duration");
    private static readonly Counter RequestCount = Metrics.CreateCounter("json_requests_total", "Total requests");
    private static readonly JsonSerializerOptions Options = new JsonSerializerOptions { MaxDepth = 128 };

    [HttpGet("serialize/flat")]
    public IActionResult SerializeFlat()
    {
        RequestCount.Inc();
        string jsonString = System.IO.File.ReadAllText("1.json");
        var obj = JsonSerializer.Deserialize<JsonNode>(jsonString, Options);
        using (Operation.Time("SerializeFlat"))
        using (SerDuration.NewTimer())
        {
            var sw = Stopwatch.StartNew();
            string serialized = JsonSerializer.Serialize(obj);
            sw.Stop();
            _logger.Information("Serialized flat JSON in {Elapsed:0.000} ms", sw.ElapsedMilliseconds);
            serialized = null;
            // Force GC for metrics testing (remove in production)
            //byte[] temp = new byte[50 * 1024 * 1024]; // Allocate ~50 MB to trigger collection
            //temp = null; // Make it eligible for GC
            GC.Collect(2, GCCollectionMode.Forced, true); // Full forced collection on all generations

            return Ok(serialized);
        }
    }

    [HttpGet("deserialize/flat")]
    public IActionResult DeserializeFlat()
    {
        RequestCount.Inc();
        string jsonString = System.IO.File.ReadAllText("1.json");
        using (Operation.Time("DeserializeFlat"))
        using (DeserDuration.NewTimer())
        {
            var sw = Stopwatch.StartNew();
            var obj = JsonSerializer.Deserialize<JsonNode>(jsonString, Options);
            sw.Stop();
            _logger.Information("Deserialized flat JSON in {Elapsed:0.000} ms", sw.ElapsedMilliseconds);
            obj = null;
            // Force GC for metrics testing (remove in production)
            //byte[] temp = new byte[50 * 1024 * 1024]; // Allocate ~50 MB to trigger collection
            //temp = null; // Make it eligible for GC
            GC.Collect(2, GCCollectionMode.Forced, true); // Full forced collection on all generations

            return Ok("Deserialization complete");
        }
    }

    [HttpGet("serialize/nested")]
    public IActionResult SerializeNested()
    {
        RequestCount.Inc();
        string jsonString = System.IO.File.ReadAllText("2.json");
        var obj = JsonSerializer.Deserialize<JsonNode>(jsonString, Options);
        using (Operation.Time("SerializeNested"))
        using (SerDuration.NewTimer())
        {
            var sw = Stopwatch.StartNew();
            string serialized = JsonSerializer.Serialize(obj);
            sw.Stop();
            _logger.Information("Serialized nested JSON in {Elapsed:0.000} ms", sw.ElapsedMilliseconds);
            serialized = null;
            // Force GC for metrics testing (remove in production)
            //byte[] temp = new byte[50 * 1024 * 1024]; // Allocate ~50 MB to trigger collection
            //temp = null; // Make it eligible for GC
            GC.Collect(2, GCCollectionMode.Forced, true); // Full forced collection on all generations

            return Ok(serialized);
        }
    }

    [HttpGet("deserialize/nested")]
    public IActionResult DeserializeNested()
    {
        RequestCount.Inc();
        string jsonString = System.IO.File.ReadAllText("2.json");
        using (Operation.Time("DeserializeNested"))
        using (DeserDuration.NewTimer())
        {
            var sw = Stopwatch.StartNew();
            var obj = JsonSerializer.Deserialize<JsonNode>(jsonString, Options);
            sw.Stop();
            _logger.Information("Deserialized nested JSON in {Elapsed:0.000} ms", sw.ElapsedMilliseconds);
            obj = null;
            // Force GC for metrics testing (remove in production)
            //byte[] temp = new byte[50 * 1024 * 1024]; // Allocate ~50 MB to trigger collection
            //temp = null; // Make it eligible for GC
            GC.Collect(2, GCCollectionMode.Forced, true); // Full forced collection on all generations

            return Ok("Deserialization complete");
        }
    }

    [HttpGet("serialize/mixed")]
    public IActionResult SerializeMixed()
    {
        RequestCount.Inc();
        string jsonString = System.IO.File.ReadAllText("3.json");
        var obj = JsonSerializer.Deserialize<JsonNode>(jsonString, Options);
        using (Operation.Time("SerializeMixed"))
        using (SerDuration.NewTimer())
        {
            var sw = Stopwatch.StartNew();
            string serialized = JsonSerializer.Serialize(obj);
            sw.Stop();
            _logger.Information("Serialized mixed JSON in {Elapsed:0.000} ms", sw.ElapsedMilliseconds);
            serialized = null;
            // Force GC for metrics testing (remove in production)
            //byte[] temp = new byte[50 * 1024 * 1024]; // Allocate ~50 MB to trigger collection
            //temp = null; // Make it eligible for GC
            GC.Collect(2, GCCollectionMode.Forced, true); // Full forced collection on all generations

            return Ok(serialized);
        }
    }

    [HttpGet("deserialize/mixed")]
    public IActionResult DeserializeMixed()
    {
        RequestCount.Inc();
        string jsonString = System.IO.File.ReadAllText("3.json");
        using (Operation.Time("DeserializeMixed"))
        using (DeserDuration.NewTimer())
        {
            var sw = Stopwatch.StartNew();
            var obj = JsonSerializer.Deserialize<JsonNode>(jsonString, Options);
            sw.Stop();
            _logger.Information("Deserialized mixed JSON in {Elapsed:0.000} ms", sw.ElapsedMilliseconds);

            obj = null;
            // Force GC for metrics testing (remove in production)
            //byte[] temp = new byte[50 * 1024 * 1024]; // Allocate ~50 MB to trigger collection
            //temp = null; // Make it eligible for GC
            GC.Collect(2, GCCollectionMode.Forced, true); // Full forced collection on all generations

            return Ok("Deserialization complete");
        }
    }
}