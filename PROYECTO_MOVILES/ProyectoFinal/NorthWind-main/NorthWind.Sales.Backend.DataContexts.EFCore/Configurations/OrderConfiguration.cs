using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;
using NorthWind.Sales.Backend.Repositories.Entities;

namespace NorthWind.Sales.Backend.DataContexts.EFCore.Configurations;

internal class OrderConfiguration : IEntityTypeConfiguration<Order>
{
    public void Configure(EntityTypeBuilder<Order> builder)
    {
        builder.Property(o => o.CustomerId)
            .IsRequired()
            .HasMaxLength(10)
            .IsFixedLength();

        builder.Property(o => o.ShipAddress)
            .IsRequired()
            .HasMaxLength(60);

        builder.Property(o => o.ShipCity)
            .HasMaxLength(15);

        builder.Property(o => o.ShipCountry)
            .HasMaxLength(15);

        builder.Property(o => o.ShipPostalCode)
            .HasMaxLength(10);

        builder.HasOne<Customer>()
            .WithMany()
            .HasForeignKey(o => o.CustomerId);

        builder.Property(o => o.EmployeeId)
            .IsRequired(false)       // Opcional: si siempre debe tener un usuario
            .HasMaxLength(100);

        // NUEVO CAMPO: Configuración del IVA
        builder.Property(o => o.Iva)
            .IsRequired() // Quita esto o pon (false) si el IVA puede ser nulo
            .HasPrecision(18, 2); // Define 18 dígitos en total, 2 de ellos decimales
    }
}