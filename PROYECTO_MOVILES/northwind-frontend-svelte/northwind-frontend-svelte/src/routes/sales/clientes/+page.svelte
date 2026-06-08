<script>
  import { onMount } from 'svelte';

  let clientes = $state([]);
  let filtroBusqueda = $state("");
  let campoBusqueda  = $state("name");
  let paginacion = $state({
    pageNumber: 1,
    pageSize: 10,
    totalRecords: 0
  });

  let loading = $state(false);
  let buscando = $state(false);
  let debounceTimeout = null;

  let notifModal = $state({ visible: false, mensaje: "" });

  let totalPaginas = $derived(Math.ceil(paginacion.totalRecords / paginacion.pageSize) || 1);

  onMount(() => {
    cargarClientes();
  });

  function mostrarError(mensaje) {
    notifModal = { visible: true, mensaje };
  }

  function cerrarModalNotif() {
    notifModal.visible = false;
  }

  function busquedaDinamica(e) {
    filtroBusqueda = e.target.value;
    buscando = true;
    if (debounceTimeout) clearTimeout(debounceTimeout);
    debounceTimeout = setTimeout(() => {
      paginacion.pageNumber = 1;
      cargarClientes();
    }, 500);
  }

  function cambiarCampo(e) {
    campoBusqueda  = e.target.value;
    filtroBusqueda = "";
    paginacion.pageNumber = 1;
    cargarClientes();
  }

  function cambiarPagina(delta) {
    const nuevaPagina = paginacion.pageNumber + delta;
    if (nuevaPagina > 0 && nuevaPagina <= totalPaginas) {
      paginacion.pageNumber = nuevaPagina;
      cargarClientes();
    }
  }

  function cambiarTamanoPagina() {
    paginacion.pageNumber = 1;
    cargarClientes();
  }

  async function cargarClientes() {
    if (!buscando) loading = true;

    try {
      const token = localStorage.getItem("token");
      const params = new URLSearchParams({
  PageNumber:      paginacion.pageNumber,
  PageSize:        paginacion.pageSize,
  OrderDescending: false,
  SearchField:     campoBusqueda  // ✅ siempre presente
});

if (filtroBusqueda) params.append("SearchTerm", filtroBusqueda);

      const res = await fetch(`https://localhost:7176/api/customers?${params.toString()}`, {
        headers: {
          'accept': 'application/json',
          'Authorization': `Bearer ${token}`
        }
      });

      if (!res.ok) throw new Error("Error al obtener datos");

      const data = await res.json();

      clientes = data.customers;
      paginacion.totalRecords = data.totalRecords;

    } catch (error) {
      console.error(error);
      mostrarError("No se pudo cargar la cartera de clientes.");
    } finally {
      loading  = false;
      buscando = false;
    }
  }
</script>

{#if notifModal.visible}
  <div class="overlay" onclick={(e) => { if (e.target === e.currentTarget) cerrarModalNotif(); }}>
    <div class="modal modal-sm">
      <div class="modal-head danger">
        <h3>⚠ Error</h3>
        <button onclick={cerrarModalNotif}>✕</button>
      </div>
      <div class="modal-body center">
        <p class="confirm-text">{notifModal.mensaje}</p>
      </div>
      <div class="modal-footer">
        <button class="btn-sec" onclick={cerrarModalNotif}>Cerrar</button>
      </div>
    </div>
  </div>
{/if}

<div class="page">
  <h2 class="page-title">Cartera de Clientes</h2>

  <div class="card">
    <div class="card-body">
      <div class="search-row">
        <div class="field field-select">
          <label>Buscar por</label>
          <select value={campoBusqueda} onchange={cambiarCampo}>
            <option value="name">Nombre</option>
            <option value="id">ID</option>
            <option value="cedula">Cédula</option>
            <option value="email">Correo</option>
          </select>
        </div>
        <div class="field field-input">
          <label>
            Término
            {#if buscando}<span class="searching">buscando...</span>{/if}
          </label>
          <input
            value={filtroBusqueda}
            oninput={busquedaDinamica}
            placeholder={
              campoBusqueda === 'id'     ? 'Ej: ALFKI, BOLID...'  :
              campoBusqueda === 'cedula' ? 'Ej: 0912345678...'     :
              campoBusqueda === 'email'  ? 'Ej: juan@correo.com...' :
                                          'Ej: Juan, Empresa...'
            }
          />
        </div>
      </div>
    </div>
  </div>

  <div class="card">
    <div class="card-head row-between">
      <div>
        <span class="card-head-label">// lista</span>
        <h3 class="card-head-title">Clientes Registrados <span class="count">{paginacion.totalRecords}</span></h3>
      </div>
      <div class="page-size-wrap">
        <label>Mostrar</label>
        <select bind:value={paginacion.pageSize} onchange={cambiarTamanoPagina}>
          <option value={5}>5</option>
          <option value={10}>10</option>
          <option value={20}>20</option>
        </select>
      </div>
    </div>

    <div class="card-body no-pad">
      <table>
        <thead>
          <tr>
            <th>ID</th>
            <th>Nombre / Compañía</th>
            <th>Cédula</th>        <!-- ← NUEVO -->
            <th>Correo</th>        <!-- ← NUEVO -->
            <th class="text-right">Saldo ($)</th>
            <th class="text-center">Estado</th>
          </tr>
        </thead>
        <tbody>
          {#if loading && clientes.length === 0 && !buscando}
            <tr><td colspan="6" class="empty">Cargando clientes...</td></tr>
          {:else if buscando}
            <tr><td colspan="6" class="empty">Buscando clientes...</td></tr>
          {:else if clientes.length === 0}
            <tr><td colspan="6" class="empty">No se encontraron clientes con ese criterio.</td></tr>
          {:else}
            {#each clientes as cliente (cliente.id)}
              <tr>
                <td class="mono">{cliente.id}</td>
                <td class="bold">{cliente.name}</td>
                <!-- ← NUEVO -->
                <td class="mono">
                  {#if cliente.cedula}
                    {cliente.cedula}
                  {:else}
                    <span class="text-muted">—</span>
                  {/if}
                </td>
                <!-- ← NUEVO -->
                <td class="email-cell">
                  {#if cliente.email}
                    <a href="mailto:{cliente.email}" class="email-link">{cliente.email}</a>
                  {:else}
                    <span class="text-muted">—</span>
                  {/if}
                </td>
                <td class="mono text-right">${cliente.currentBalance ? cliente.currentBalance.toFixed(2) : '0.00'}</td>
                <td class="text-center">
                  {#if cliente.currentBalance > 0}
                    <span class="badge badge-ok">Con Saldo</span>
                  {:else}
                    <span class="badge badge-neutral">Sin Deuda</span>
                  {/if}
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
          <button class="btn-text" onclick={() => cambiarPagina(-1)} disabled={paginacion.pageNumber === 1}>‹ Anterior</button>
          <button class="btn-text" onclick={() => cambiarPagina(1)}  disabled={paginacion.pageNumber >= totalPaginas}>Siguiente ›</button>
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

  /* ── Búsqueda con combo ── */
  .search-row { display: flex; gap: 12px; align-items: flex-end; }
  .field-select { flex: 0 0 160px; }
  .field-input  { flex: 1; }

  /* ── Campos ── */
  .field { display: flex; flex-direction: column; gap: 5px; }
  .field label { font-size: 11px; font-weight: 600; letter-spacing: 1px; text-transform: uppercase; color: #666; }
  .field input, .field select {
    height: 44px; border: 1.5px solid #ddd; background: #fafafa;
    font-family: 'Syne', sans-serif; font-size: 14px; color: #0d0d0d;
    padding: 0 12px; outline: none; transition: border-color 0.15s;
  }
  .field input:focus, .field select:focus { border-color: #0d0d0d; background: #fff; }
  .searching { font-style: italic; font-size: 10px; color: #0d0d0d; text-transform: lowercase; margin-left: 5px; }

  /* ── Botones ── */
  .btn-sec { background: #f0ede6; color: #0d0d0d; border: 1px solid #ddd; font-family: 'Space Mono', monospace; font-size: 12px; padding: 12px 20px; cursor: pointer; }

  /* ── Tabla ── */
  table { width: 100%; border-collapse: collapse; }
  thead tr { background: #0d0d0d; }
  thead th { padding: 12px 16px; text-align: left; font-family: 'Space Mono', monospace; font-size: 10px; font-weight: 700; color: #e8ff47; letter-spacing: 1px; text-transform: uppercase; }
  tbody tr { border-bottom: 1px solid #f0ede6; transition: background 0.1s; }
  tbody tr:hover { background: #faf9f6; }
  tbody td { padding: 12px 16px; font-size: 13px; color: #333; }
  .bold       { font-weight: 700; color: #0d0d0d; font-size: 13px; }
  .mono       { font-family: 'Space Mono', monospace; font-size: 12px; }
  .text-muted { color: #bbb; }
  .text-right  { text-align: right; }
  .text-center { text-align: center; }
  .empty { text-align: center; padding: 40px !important; color: #999; font-style: italic; }

  /* ── Email ← NUEVO ── */
  .email-cell { max-width: 200px; overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
  .email-link { font-family: 'Space Mono', monospace; font-size: 11px; color: #0d0d0d; text-decoration: none; border-bottom: 1px dashed #ccc; }
  .email-link:hover { border-bottom-color: #0d0d0d; }

  /* ── Badges ── */
  .badge { font-family: 'Space Mono', monospace; font-size: 10px; font-weight: 700; letter-spacing: 0.5px; padding: 3px 8px; text-transform: uppercase; }
  .badge-ok      { background: #e8ff47; color: #0d0d0d; }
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

  /* ── Modal ── */
  .overlay { position: fixed; inset: 0; background: rgba(0,0,0,0.6); display: flex; align-items: center; justify-content: center; z-index: 1000; }
  .modal { background: #fff; width: 100%; max-width: 640px; max-height: 90vh; overflow-y: auto; border: 1px solid #e8e3da; }
  .modal-sm { max-width: 400px; }
  .modal-head { display: flex; align-items: center; justify-content: space-between; padding: 18px 22px; background: #0d0d0d; }
  .modal-head h3 { font-size: 14px; font-weight: 700; color: #fff; }
  .modal-head.danger { background: #c0392b; }
  .modal-head button { background: none; border: none; color: #fff; font-size: 16px; cursor: pointer; }
  .modal-body { padding: 22px; }
  .modal-body.center { text-align: center; }
  .modal-footer { display: flex; gap: 10px; padding: 16px 22px; border-top: 1px solid #f0ede6; justify-content: flex-end; }
  .confirm-text { font-size: 16px; font-weight: 700; margin-bottom: 8px; }
</style>