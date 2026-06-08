namespace NorthWind.Sales.Entities.Dtos.Orders.GetOrders
{
    public record OrderListItemDto(
        int OrderId,
        string CustomerId,
        string CustomerName,
        DateTime OrderDate,
        string ShipCity,
        string ShipCountry,
        decimal Iva,           // ← NUEVO CAMPO: IVA
        decimal TotalAmount,
        int ItemCount
    );
}