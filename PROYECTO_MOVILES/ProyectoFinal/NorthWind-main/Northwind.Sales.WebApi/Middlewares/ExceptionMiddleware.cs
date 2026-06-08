using Microsoft.AspNetCore.Http;
using NorthWind.DomainLogs.Entities.Interfaces; // Para IDomainLogsRepository
// 👇 EL CAMBIO ESTÁ AQUÍ: Usamos el ValueObject del Dominio en lugar del Entity de la BD 👇
using NorthWind.DomainLogs.Entities.ValueObjects;
using System;
using System.Threading.Tasks;

namespace NorthWind.Sales.WebApi.Middlewares
{
    public class ExceptionMiddleware
    {
        private readonly RequestDelegate _next;

        public ExceptionMiddleware(RequestDelegate next)
        {
            _next = next;
        }

        // El repositorio se inyecta aquí (en InvokeAsync) porque cambia por cada petición HTTP
        public async Task InvokeAsync(HttpContext httpContext, IDomainLogsRepository repository)
        {
            try
            {
                // Intentamos ejecutar la petición HTTP de manera normal
                await _next(httpContext);
            }
            catch (Exception ex)
            {
                // Si CUALQUIER error ocurre en cualquier parte de tu API, cae aquí.
                await HandleExceptionAsync(httpContext, ex, repository);
            }
        }

        private async Task HandleExceptionAsync(HttpContext context, Exception exception, IDomainLogsRepository repository)
        {
            var errorLog = new ErrorLog(
                exception.Message,
                exception.StackTrace ?? "Sin StackTrace",
                exception.Source ?? "API",
                context.User?.Identity?.Name ?? "Anónimo"
            );

            try
            {
                await repository.AddError(errorLog);
                // Fuerza un guardado aquí si no estás seguro de que el repo lo haga
            }
            catch (Exception dbEx)
            {
                // Si entra aquí, el problema es que la BD rechazó el log (campos, permisos, etc.)
                Console.WriteLine($"Error guardando log: {dbEx.Message}");
            }

            context.Response.ContentType = "application/json";
            context.Response.StatusCode = 500;
            await context.Response.WriteAsync("{\"message\": \"Error capturado y (ojalá) guardado.\"}");
        }
    }
}