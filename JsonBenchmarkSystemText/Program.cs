using System.Diagnostics.Metrics;
using Microsoft.AspNetCore.Hosting;
using Prometheus;
using Prometheus.DotNetRuntime;
using Serilog;
using SerilogTimings;
using OpenTelemetry;
using OpenTelemetry.Resources;
using OpenTelemetry.Metrics;
using OpenTelemetry.Instrumentation.Runtime;

var builder = WebApplication.CreateBuilder(args);
// Add services to the container.
builder.Services.AddControllers();
builder.Services.AddSwaggerGen();
// Serilog configuration
Log.Logger = new LoggerConfiguration()
    .WriteTo.Console()
    .WriteTo.File("logs/timings.log", rollingInterval: RollingInterval.Day)
    .CreateLogger();
builder.Host.UseSerilog();

// Add OpenTelemetry for metrics including GC RAM
builder.Services.AddOpenTelemetry()
    .ConfigureResource(r => r.AddService("JsonBenchmarkSystemText"))
    .WithMetrics(m => m
        .AddRuntimeInstrumentation()  // Captures GC allocations
        .AddPrometheusExporter());

var app = builder.Build();
// Configure the HTTP request pipeline.
app.UseSerilogRequestLogging();
app.UseHttpsRedirection();
app.UseHttpMetrics();
app.MapControllers();
app.MapMetrics(); // Expose /metrics endpoint
using var runtimeStats = DotNetRuntimeStatsBuilder.Customize()
    .WithGcStats(CaptureLevel.Verbose) // Enable GC metrics specifically
    .WithThreadPoolStats()
    .StartCollecting();
app.UseSwagger();
app.UseSwaggerUI();
app.Run();