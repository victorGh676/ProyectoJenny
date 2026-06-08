namespace NorthWind.Sales.Entities.Dtos.Products.GetProducts;

/// <summary>
/// DTO para parámetros de consulta de productos con paginación y filtros.
/// </summary>
public class GetProductsQueryDto
{
    // ========== PAGINACIÓN ==========
    public int PageNumber { get; set; } = 1;
    public int PageSize { get; set; } = 10;

    // ========== FILTROS ==========
    public string? SearchTerm { get; set; }
    public string SearchField { get; set; } = "name"; // ← NUEVO: "name" | "id"
    public decimal? MinPrice { get; set; }
    public decimal? MaxPrice { get; set; }
    public bool? IsLowStock { get; set; }

    // ========== ORDENAMIENTO ==========
    public string? OrderBy { get; set; } = "name";
    public bool OrderDescending { get; set; } = false;

    // Validar valores
    public void Validate()
    {
        if (PageNumber < 1) PageNumber = 1;
        if (PageSize < 1) PageSize = 10;
        if (PageSize > 100) PageSize = 100;

        // Normalizar SearchField a valores válidos
        SearchField = SearchField?.ToLower() switch
        {
            "id" => "id",
            _ => "name"  // default
        };
    }
}