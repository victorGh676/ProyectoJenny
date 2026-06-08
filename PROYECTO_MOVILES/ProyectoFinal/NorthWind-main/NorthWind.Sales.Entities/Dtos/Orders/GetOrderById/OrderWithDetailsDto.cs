namespace NorthWind.Sales.Entities.Dtos.Orders.GetOrderById
{
    /// <summary>
    /// DTO completo de una orden con todos sus campos y detalles, incluyendo el IVA.
    /// </summary>
    public record OrderWithDetailsDto(
        int OrderId,
        string CustomerId,
        string CustomerName,
        DateTime OrderDate,
        string ShipAddress,
        string ShipCity,
        string ShipCountry,
        string ShipPostalCode,
        decimal Iva,             // ← NUEVO CAMPO AGREGADO AQUÍ
        decimal TotalAmount,
        int ItemCount,
        IEnumerable<OrderDetailItemDto> OrderDetails
    );
}