using System.Collections.Concurrent;

var builder = WebApplication.CreateBuilder(args);
var app = builder.Build();

// Config preko env varijabli (vezba za ConfigMap/Secret kasnije): APP_GREETING
var greeting = app.Configuration["APP_GREETING"] ?? "Hello from TodoApi";

var todos = new ConcurrentDictionary<int, Todo>();
var nextId = 0;

app.MapGet("/", () => greeting);
// Verzija je deo image-a, pa se posle rollout-a i rollback-a vidi koji image odgovara. Uskladi sa tagom.
app.MapGet("/health", () => Results.Ok(new { status = "healthy", version = "v2" }));

var api = app.MapGroup("/todos");
api.MapGet("/", () => todos.Values.OrderBy(t => t.Id));
api.MapGet("/{id:int}", (int id) => todos.TryGetValue(id, out var t) ? Results.Ok(t) : Results.NotFound());
api.MapPost("/", (NewTodo input) =>
{
    var id = Interlocked.Increment(ref nextId);
    var todo = new Todo(id, input.Title, false);
    todos[id] = todo;
    return Results.Created($"/todos/{id}", todo);
});
api.MapPut("/{id:int}", (int id, NewTodo input) =>
    todos.TryGetValue(id, out var t)
        ? Results.Ok(todos[id] = t with { Title = input.Title, Done = input.Done })
        : Results.NotFound());
api.MapDelete("/{id:int}", (int id) => todos.TryRemove(id, out _) ? Results.NoContent() : Results.NotFound());

app.Run();

record Todo(int Id, string Title, bool Done);
record NewTodo(string Title, bool Done = false);

public partial class Program { }
