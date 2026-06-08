using NorthWind.Sales.Backend.Controllers.Logs;

namespace Microsoft.AspNetCore.Builder;
public static class EndpointsContainer
{
    public static WebApplication MapNorthWindSalesEndpoints(
   this WebApplication app)
    {
        app.UseOrdersController();
        app.UseMembershipEndpoints();
        app.UseProductsController();
        app.UseCustomersController();
        app.UseLogsController();
        app.UsePaymentsController();
        app.MapControllers();

        return app;
    }
}
