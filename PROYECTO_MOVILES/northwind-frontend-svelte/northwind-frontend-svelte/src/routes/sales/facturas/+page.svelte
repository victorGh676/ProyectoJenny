<script>
  import { onMount } from 'svelte';
  import { goto } from '$app/navigation';

  // ─── ESTADO (Svelte 5 Runes) ──────────────────────────────────────────────
  let facturas = $state([]);
  let filtros = $state({
    searchBy: "orderId", // Valor por defecto del combo box
    searchTerm: "",
    fromDate: "",
    toDate: ""
  });
  
  let paginacion = $state({
    pageNumber: 1,
    pageSize: 10,
    totalCount: 0,
    totalPages: 0,
    hasPreviousPage: false,
    hasNextPage: false
  });
  
  let loading = $state(false);
  let buscando = $state(false);
  let loadingDetalle = $state(false);
  let debounceTimeout = null;
  
  let detalle = $state(null);
  let detalleModalVisible = $state(false);

  // ─── COMPUTED ($derived) ──────────────────────────────────────────────────
  let totalPaginas = $derived(paginacion.totalPages || 1);

  // ─── CICLO DE VIDA ────────────────────────────────────────────────────────
  onMount(() => {
    cargarFacturas();
  });

  // ─── FORMATOS ─────────────────────────────────────────────────────────────
  function formatearFecha(fecha) {
    if (!fecha) return '-';
    return new Date(fecha).toLocaleDateString('es-ES', { year: 'numeric', month: 'short', day: 'numeric' });
  }

  // ─── NAVEGACIÓN Y MODALES ─────────────────────────────────────────────────
  function imprimirFactura(orderId) {
    cerrarModal();
    goto(`/sales/invoice/${orderId}`);
  }

  function cerrarModal() {
    detalleModalVisible = false;
  }

  // ─── LÓGICA DE BÚSQUEDA ───────────────────────────────────────────────────
  function busquedaDinamica() {
    if (filtros.searchBy === "customerId") {
      filtros.searchTerm = filtros.searchTerm.toUpperCase(); // Forzamos mayúsculas solo para ID
    }
    
    buscando = true;
    if (debounceTimeout) clearTimeout(debounceTimeout);
    
    debounceTimeout = setTimeout(() => {
      paginacion.pageNumber = 1;
      cargarFacturas(); 
    }, 600);
  }

  function cambiarFiltroBusqueda() {
    filtros.searchTerm = ""; // Limpiamos el texto al cambiar la opción del combo
    paginacion.pageNumber = 1;
    cargarFacturas();
  }

  function buscarFacturas() {
    paginacion.pageNumber = 1;
    cargarFacturas();
  }

  // ─── API CRUD Y FILTROS ───────────────────────────────────────────────────
  async function cargarFacturas() {
  loading = true;
  try {
    const token = localStorage.getItem("token");
    const params = new URLSearchParams({
      PageNumber:      paginacion.pageNumber,
      PageSize:        paginacion.pageSize,
      OrderDescending: true,
      SearchField:     filtros.searchBy  // ✅ siempre presente
    });

    if (filtros.searchTerm) params.append("SearchTerm", filtros.searchTerm);
    if (filtros.fromDate)   params.append("FromDate",   filtros.fromDate);
    if (filtros.toDate)     params.append("ToDate",     filtros.toDate);

    const url = `https://localhost:7176/api/orders?${params.toString()}`;
    const res = await fetch(url, {
      headers: {
        'accept': 'application/json',
        'Authorization': `Bearer ${token}`
      }
    });

    if (!res.ok) throw new Error("Error al obtener facturas");
    const data = await res.json();

    facturas               = data.items;
    paginacion.totalCount  = data.totalCount;
    paginacion.totalPages  = data.totalPages;
    paginacion.hasPreviousPage = data.hasPreviousPage;
    paginacion.hasNextPage     = data.hasNextPage;

  } catch (err) {
    console.error("Error:", err);
  } finally {
    loading  = false;
    buscando = false;
  }
}

  function cambiarPagina(delta) {
    const nuevaPagina = paginacion.pageNumber + delta;
    if (nuevaPagina > 0 && nuevaPagina <= paginacion.totalPages) {
      paginacion.pageNumber = nuevaPagina;
      cargarFacturas();
    }
  }

  function cambiarTamanoPagina() {
    paginacion.pageNumber = 1;
    cargarFacturas();
  }

  async function verDetalle(id) {
    loadingDetalle = true;
    detalle = null; 
    detalleModalVisible = true;
    
    try {
      const token = localStorage.getItem("token");
      const res = await fetch(`https://localhost:7176/GetOrderById/${id}`, {
        headers: { 'Authorization': `Bearer ${token}` }
      });
      if (!res.ok) throw new Error("Error detalle");
      detalle = await res.json();
    } catch (err) { 
      console.error(err); 
    } finally { 
      loadingDetalle = false; 
    }
  }
</script>

{#if detalleModalVisible}
  <div class="overlay" onclick={(e) => { if (e.target === e.currentTarget) cerrarModal(); }}>
    <div class="modal">
      <div class="modal-head">
        <h3>
          Orden #{detalle?.orderId || '...'}
          {#if detalle}
            <span class="modal-sub-title">| {formatearFecha(detalle.orderDate)}</span>
          {/if}
        </h3>
        <button onclick={cerrarModal}>✕</button>
      </div>
      
      <div class="modal-body">
        {#if loadingDetalle}
          <div class="loading-center">Cargando detalles de la factura...</div>
        {:else if detalle}
          
          <div class="client-selected-box mb-20">
            <div class="client-avatar">{detalle.customerName.charAt(0).toUpperCase()}</div>
            <div class="client-info">
              <span class="bold" style="font-size: 16px;">{detalle.customerName}</span>
              <span class="mono text-muted">ID: {detalle.customerId}</span>
            </div>
            <div class="client-balance">
              <span class="mono text-muted">Envío</span>
              <span class="bold" style="font-size: 12px; text-transform: uppercase;">{detalle.shipCity}</span>
            </div>
          </div>

          <div class="info-box mb-20">
            <span class="mono text-muted">Dirección: {detalle.shipAddress}</span><br/>
            <span class="mono text-muted">País: {detalle.shipCountry} · C.P: {detalle.shipPostalCode || 'N/A'}</span>
          </div>

          <table>
            <thead>
              <tr>
                <th>Producto</th>
                <th class="text-center">Cant.</th>
                <th class="text-right">Precio</th>
                <th class="text-right">Subtotal</th>
              </tr>
            </thead>
            <tbody>
              {#each detalle.orderDetails as item}
                <tr>
                  <td class="bold">{item.productName}</td>
                  <td class="mono text-center">{item.quantity}</td>
                  <td class="mono text-right">${item.unitPrice.toFixed(2)}</td>
                  <td class="mono text-right bold">${item.subtotal.toFixed(2)}</td>
                </tr>
              {/each}
            </tbody>
          </table>

          <div class="totals-section">
            <div class="totals-info">
              <span class="mono text-muted">{detalle.itemCount} Items</span>
            </div>
            <div class="totals-calc">
  <!-- Subtotal -->
  <div class="total-row">
    <span class="mono text-muted">Subtotal</span>
    <span class="bold">${detalle.totalAmount.toFixed(2)}</span>
  </div>
  
  <!-- IVA Calculado -->
  <div class="total-row">
    <span class="mono text-muted">Impuestos ({detalle.iva || 0}%)</span>
    <span class="bold">${(detalle.totalAmount * ((detalle.iva || 0) / 100)).toFixed(2)}</span>
  </div>

  <div style="height: 1px; background: #eee; margin: 8px 0;"></div>

  <!-- Total Real -->
  <div class="total-row grand-total">
    <span>TOTAL NETO</span>
    <span style="color: #6a7a00;">${(detalle.totalAmount + (detalle.totalAmount * ((detalle.iva || 0) / 100))).toFixed(2)}</span>
  </div>
</div>
          </div>

        {/if}
      </div>
      
      <div class="modal-footer">
        <button class="btn-sec" onclick={cerrarModal}>Cerrar</button>
        {#if detalle}
          <button class="btn-primary" onclick={() => imprimirFactura(detalle.orderId)}>
            Imprimir Factura
          </button>
        {/if}
      </div>
    </div>
  </div>
{/if}

<div class="page">
  <h2 class="page-title">Historial de Facturas</h2>

  <div class="card">
    <div class="card-head">
      <span class="card-head-label">// filtros de búsqueda</span>
    </div>
    <div class="card-body">
      <div class="grid" style="grid-template-columns: 2fr 1fr 1fr;">
  
        <div class="field">
          <label>Buscar por {#if buscando}<span class="searching">buscando...</span>{/if}</label>
          <div class="search-combo">
            <!-- Combo box -->
            <select bind:value={filtros.searchBy} onchange={cambiarFiltroBusqueda}>
              <option value="orderId">N° Orden</option>
              <option value="customerName">Nombre Cliente</option>
              <option value="customerId">ID Cliente</option>
            </select>
            
            <!-- Input de búsqueda -->
            <input 
              bind:value={filtros.searchTerm} 
              oninput={busquedaDinamica} 
              placeholder={
                filtros.searchBy === 'orderId' ? 'Ej: 10248' : 
                filtros.searchBy === 'customerName' ? 'Ej: Ana Trujillo' : 'Ej: ALFKI'
              } 
              maxlength={filtros.searchBy === 'customerId' ? "5" : "50"}
            />
          </div>
        </div>

        <div class="field">
          <label>Desde (Fecha)</label>
          <input type="date" bind:value={filtros.fromDate} onchange={buscarFacturas} />
        </div>

        <div class="field">
          <label>Hasta (Fecha)</label>
          <input type="date" bind:value={filtros.toDate} onchange={buscarFacturas} />
        </div>

      </div>
    </div>
  </div>

  <div class="card">
    <div class="card-head row-between">
      <div>
        <span class="card-head-label">// lista</span>
        <h3 class="card-head-title">Órdenes de Venta <span class="count">{paginacion.totalCount}</span></h3>
      </div>
      <div class="page-size-wrap">
        <label>Mostrar</label>
        <select bind:value={paginacion.pageSize} onchange={cambiarTamanoPagina}>
          <option value={5}>5</option>
          <option value={10}>10</option>
          <option value={20}>20</option>
          <option value={50}>50</option>
        </select>
      </div>
    </div>

    <div class="card-body no-pad">
      <table>
        <thead>
          <tr>
            <th>N° Orden</th>
            <th>Cliente</th>
            <th>Fecha</th>
            <th>Ciudad Envío</th>
            <th class="text-right">Total ($)</th>
            <th class="text-center">Acciones</th>
          </tr>
        </thead>
        <tbody>
          {#if loading && facturas.length === 0}
            <tr><td colspan="6" class="empty">Cargando facturas...</td></tr>
          {:else if buscando}
            <tr><td colspan="6" class="empty">Buscando facturas...</td></tr>
          {:else if facturas.length === 0}
            <tr><td colspan="6" class="empty">No se encontraron facturas con esos filtros.</td></tr>
          {:else}
            {#each facturas as factura (factura.orderId)}
              <tr>
                <td class="bold">#{factura.orderId}</td>
                <td>
                  <div class="bold">{factura.customerName}</div>
                  <div class="badge badge-neutral" style="margin-top: 4px; display: inline-block;">{factura.customerId}</div>
                </td>
                <td class="mono">{formatearFecha(factura.orderDate)}</td>
                <td class="mono text-muted">{factura.shipCity}</td>
                <td class="mono text-right bold" style="color: #6a7a00;">
  ${(factura.totalAmount + (factura.totalAmount * ((factura.iva || 0) / 100))).toFixed(2)}
</td>
                <td class="text-center">
                  <div class="actions" style="justify-content: center;">
                    <button class="btn-edit" onclick={() => verDetalle(factura.orderId)}>Ver Detalle</button>
                  </div>
                </td>
              </tr>
            {/each}
          {/if}
        </tbody>
      </table>
    </div>

    {#if totalPaginas > 0 && !buscando}
      <div class="pagination">
        <span class="pag-info">Página <strong>{paginacion.pageNumber}</strong> de <strong>{totalPaginas}</strong></span>
        <div class="pag-btns">
          <button class="btn-text" onclick={() => cambiarPagina(-1)} disabled={paginacion.pageNumber === 1}>
            ‹ Anterior
          </button>
          <button class="btn-text" onclick={() => cambiarPagina(1)} disabled={paginacion.pageNumber >= totalPaginas}>
            Siguiente ›
          </button>
        </div>
      </div>
    {/if}
  </div>
</div>

<style>
  /* ── Base ── */
  .page { display: flex; flex-direction: column; gap: 24px; font-family: 'Syne', sans-serif; }
  .page-title { font-size: 22px; font-weight: 700; color: #0d0d0d; display: flex; align-items: center; gap: 10px; }
  .page-title::before { content: '//'; font-family: 'Space Mono', monospace; color: #e8ff47; background: #0d0d0d; padding: 2px 6px; font-size: 14px; }

  /* ── Card ── */
  .card { background: #fff; border: 1px solid #e8e3da; }
  .card-head { padding: 18px 22px; border-bottom: 1px solid #e8e3da; background: #0d0d0d; }
  .card-head.row-between { display: flex; align-items: center; justify-content: space-between; }
  .card-head-label { font-family: 'Space Mono', monospace; font-size: 10px; color: #e8ff47; letter-spacing: 1px; display: block; margin-bottom: 2px; }
  .card-head-title { font-size: 14px; font-weight: 700; color: #fff; display: flex; align-items: center; gap: 10px; }
  .count { background: #e8ff47; color: #0d0d0d; font-family: 'Space Mono', monospace; font-size: 11px; font-weight: 700; padding: 2px 8px; }
  .card-body { padding: 22px; }
  .card-body.no-pad { padding: 0; }

  /* ── Grid y Campos ── */
  .grid { display: grid; gap: 16px; }
  .field { display: flex; flex-direction: column; gap: 5px; }
  .field label { font-size: 11px; font-weight: 600; letter-spacing: 1px; text-transform: uppercase; color: #666; }
  .field input, .field select {
    height: 44px; border: 1.5px solid #ddd; background: #fafafa;
    font-family: 'Syne', sans-serif; font-size: 14px; color: #0d0d0d;
    padding: 0 12px; outline: none; transition: border-color 0.15s;
  }
  .field select {
  appearance: auto; /* Fuerza al navegador a mostrar la flecha de opciones */
  -webkit-appearance: menulist; /* Soporte para Safari/Chrome */
  -moz-appearance: menulist; /* Soporte para Firefox */
  cursor: pointer;
}
  .field input:focus, .field select:focus { border-color: #0d0d0d; background: #fff; }
  .searching { font-style: italic; font-size: 10px; color: #0d0d0d; text-transform: lowercase; margin-left: 5px;}
  
  .mb-20 { margin-bottom: 20px; }

  /* ── Botones ── */
  .btn-primary { background: #0d0d0d; color: #e8ff47; border: none; font-family: 'Space Mono', monospace; font-size: 11px; font-weight: 700; letter-spacing: 1px; padding: 10px 20px; cursor: pointer; text-transform: uppercase; transition: background 0.15s; }
  .btn-primary:hover:not(:disabled) { background: #222; }
  .btn-primary:disabled { opacity: 0.5; cursor: not-allowed; }
  .btn-sec { background: #f0ede6; color: #0d0d0d; border: 1px solid #ddd; font-family: 'Space Mono', monospace; font-size: 11px; font-weight: 700; text-transform: uppercase; padding: 10px 20px; cursor: pointer; }
  
  /* ── Tabla ── */
  table { width: 100%; border-collapse: collapse; }
  thead tr { background: #fafafa; border-bottom: 1px solid #ddd; }
  thead th { padding: 12px 16px; text-align: left; font-family: 'Space Mono', monospace; font-size: 10px; font-weight: 700; color: #666; letter-spacing: 1px; text-transform: uppercase; }
  tbody tr { border-bottom: 1px solid #f0ede6; transition: background 0.1s; }
  tbody tr:hover { background: #faf9f6; }
  tbody td { padding: 12px 16px; font-size: 13px; color: #333; vertical-align: middle;}
  
  .bold  { font-weight: 700; color: #0d0d0d; font-size: 13px; }
  .mono  { font-family: 'Space Mono', monospace; font-size: 12px; }
  .text-muted { color: #888; }
  .text-right { text-align: right; }
  .text-center { text-align: center; }
  .empty { text-align: center; padding: 40px !important; color: #999; font-style: italic; }

  /* ── Acciones Tabla ── */
  .actions { display: flex; gap: 6px; }
  .btn-edit { background: #f0ede6; color: #0d0d0d; border: 1px solid #ddd; padding: 6px 12px; font-size: 10px; font-weight: 700; cursor: pointer; font-family: 'Space Mono', monospace; text-transform: uppercase; }
  .btn-edit:hover { background: #e8e3da; }

  /* ── Badges ── */
  .badge { font-family: 'Space Mono', monospace; font-size: 10px; font-weight: 700; letter-spacing: 0.5px; padding: 3px 8px; text-transform: uppercase; }
  .badge-neutral { background: #f0ede6; color: #555; border: 1px solid #ddd; }

  /* ── Paginación ── */
  .pagination { display: flex; align-items: center; justify-content: space-between; padding: 14px 22px; border-top: 1px solid #f0ede6; }
  .pag-info { font-size: 12px; color: #999; font-family: 'Space Mono', monospace; }
  .pag-btns { display: flex; gap: 8px; }
  .btn-text { background: none; border: none; font-family: 'Space Mono', monospace; font-size: 12px; font-weight: 700; color: #0d0d0d; cursor: pointer; padding: 6px 12px; transition: background 0.15s; }
  .btn-text:hover:not(:disabled) { background: #f0ede6; }
  .btn-text:disabled { opacity: 0.3; cursor: not-allowed; }

  /* ── Page size ── */
  .page-size-wrap { display: flex; align-items: center; gap: 8px; }
  .page-size-wrap label { font-size: 11px; color: #ccc; font-family: 'Space Mono', monospace; }
  .page-size-wrap select { background: rgba(255,255,255,0.1); color: #fff; border: 1px solid rgba(255,255,255,0.2); padding: 4px 8px; font-family: 'Space Mono', monospace; font-size: 12px; }

  /* ── Modal overlay ── */
  .overlay { position: fixed; inset: 0; background: rgba(0,0,0,0.6); display: flex; align-items: center; justify-content: center; z-index: 1000; }
  .modal { background: #fff; width: 100%; max-width: 640px; max-height: 90vh; overflow-y: auto; border: 1px solid #e8e3da; display: flex; flex-direction: column;}
  .modal-head { display: flex; align-items: center; justify-content: space-between; padding: 18px 22px; background: #0d0d0d; }
  .modal-head h3 { font-size: 14px; font-weight: 700; color: #fff; margin:0;}
  .modal-sub-title { color: #888; font-weight: 400; font-family: 'Space Mono', monospace; font-size: 11px; margin-left: 8px; }
  .modal-head button { background: none; border: none; color: #fff; font-size: 16px; cursor: pointer; }
  .modal-body { padding: 22px; flex:1; }
  .modal-footer { display: flex; gap: 10px; padding: 18px 22px; border-top: 1px solid #f0ede6; justify-content: flex-end; background: #fafafa;}
  .loading-center { text-align: center; padding: 40px; font-family: 'Space Mono', monospace; color: #999; }

  /* ── Client Selected Box (Estilos reusados) ── */
  .client-selected-box { display: flex; align-items: center; gap: 16px; background: #fafafa; border: 1px solid #e8e3da; padding: 15px 20px; }
  .client-avatar { width: 40px; height: 40px; background: #0d0d0d; color: #e8ff47; font-family: 'Space Mono', monospace; font-size: 16px; font-weight: 700; display: flex; align-items: center; justify-content: center; }
  .client-info { flex: 1; display: flex; flex-direction: column; gap: 2px; }
  .client-balance { display: flex; flex-direction: column; align-items: flex-end; gap: 2px; }
  
  .info-box { background: #f9f9f9; padding: 12px 16px; border-left: 4px solid #ddd; }

  /* ── Totals Section ── */
  .totals-section { display: flex; justify-content: space-between; align-items: flex-end; padding: 20px 0 0 0; border-top: 1px solid #e8e3da; margin-top: 20px; }
  .totals-info { flex: 1; }
  .totals-calc { width: 250px; display: flex; flex-direction: column; gap: 8px; }
  .total-row { display: flex; justify-content: space-between; font-size: 13px; }
  .grand-total { font-family: 'Space Mono', monospace; font-size: 18px; font-weight: 700; color: #0d0d0d; }

  /* ── Search Combo ── */
  .search-combo { display: flex; gap: 8px; }
  .search-combo select { flex: 0 0 140px; }
  .search-combo input { flex: 1; }
</style>