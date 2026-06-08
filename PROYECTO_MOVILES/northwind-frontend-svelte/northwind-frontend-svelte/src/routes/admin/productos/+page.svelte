<script>
  import { onMount } from 'svelte';

  // ─── ESTADO (Svelte 5 Runes) ──────────────────────────────────────────────
  let productos = $state([]);
  let filtroBusqueda = $state("");
  let campoBusqueda   = $state("name");
  let buscando = $state(false);
  let searchTimeout = null;

  let paginacion = $state({
    pageNumber: 1,
    pageSize: 10,
    totalCount: 0,
    totalPages: 0,
    hasPreviousPage: false,
    hasNextPage: false
  });

  let nuevoProducto = $state({ name: "", unitPrice: null, unitsInStock: null, profilePictureBase64: null });
  let erroresValidacion = $state({});

  let productoEditando = $state({ id: 0, name: "", unitPrice: 0, unitsInStock: 0, profilePictureBase64: null });
  let erroresEdicion = $state({});

  // Imágenes
  let previewProducto = $state(null);
  let previewProductoEdicion = $state(null);
  let inputImagenProducto;
  let inputImagenProductoEdicion;

  let loading = $state(false);
  let loadingData = $state(false);

  // Modales personalizados
  let notifModal = $state({ visible: false, tipo: "", mensaje: "", accion: null });
  let modalEditarVisible = $state(false);

  // ─── COMPUTED ($derived) ──────────────────────────────────────────────────
  let totalPaginas = $derived(
    paginacion.totalPages || (paginacion.totalCount && paginacion.pageSize ? Math.ceil(paginacion.totalCount / paginacion.pageSize) : 1)
  );

  let paginasVisibles = $derived((() => {
    const range = 2;
    const current = paginacion.pageNumber;
    const total = totalPaginas;
    let start = Math.max(1, current - range);
    let end = Math.min(total, current + range);

    if (end - start + 1 < 5 && total >= 5) {
      if (start === 1) end = 5;
      else if (end === total) start = total - 4;
    }

    const pages = [];
    for (let i = start; i <= end; i++) {
      pages.push(i);
    }
    return pages;
  })());

  // ─── CICLO DE VIDA ────────────────────────────────────────────────────────
  onMount(() => {
    cargarProductos();
  });

  // ─── HELPERS IMÁGENES ─────────────────────────────────────────────────────
  function obtenerUrlImagen(base64) {
    if (!base64) return null;
    if (base64.startsWith('data:image')) return base64;
    let mime = 'image/jpeg';
    if (base64.startsWith('iVBORw')) mime = 'image/png';
    else if (base64.startsWith('R0lGOD')) mime = 'image/gif';
    else if (base64.startsWith('UklGR')) mime = 'image/webp';
    return `data:${mime};base64,${base64}`;
  }

  function seleccionarImagenProducto(event) {
    const file = event.target.files[0];
    if (!file) return;
    if (file.size > 5 * 1024 * 1024) return mostrarNotificacion("error", "Máximo 5MB");
    const reader = new FileReader();
    reader.onload = (e) => {
      previewProducto = e.target.result;
      nuevoProducto.profilePictureBase64 = e.target.result.split(',')[1];
    };
    reader.readAsDataURL(file);
  }

  function limpiarImagenProducto() {
    previewProducto = null;
    nuevoProducto.profilePictureBase64 = null;
    if (inputImagenProducto) inputImagenProducto.value = '';
  }

  function seleccionarImagenProductoEdicion(event) {
    const file = event.target.files[0];
    if (!file) return;
    if (file.size > 5 * 1024 * 1024) return mostrarNotificacion("error", "Máximo 5MB");
    const reader = new FileReader();
    reader.onload = (e) => {
      previewProductoEdicion = e.target.result;
      productoEditando.profilePictureBase64 = e.target.result.split(',')[1];
    };
    reader.readAsDataURL(file);
  }

  function limpiarImagenProductoEdicion() {
    previewProductoEdicion = null;
    if (inputImagenProductoEdicion) inputImagenProductoEdicion.value = '';
  }

  // ─── MÉTODOS Y MODALES ────────────────────────────────────────────────────
  function handleBusqueda(e) {
    filtroBusqueda = e.target.value;
    if (searchTimeout) clearTimeout(searchTimeout);
    buscando = true;
    searchTimeout = setTimeout(() => {
      paginacion.pageNumber = 1;
      cargarProductos();
    }, 500);
  }

  function cambiarCampo(e) {
  campoBusqueda  = e.target.value;
  filtroBusqueda = "";
  paginacion.pageNumber = 1;
  cargarProductos();
}

  function irAPagina(numero) {
    if (numero === paginacion.pageNumber) return;
    paginacion.pageNumber = numero;
    cargarProductos();
  }

  function cambiarPagina(delta) {
    const nuevaPagina = paginacion.pageNumber + delta;
    if (nuevaPagina > 0 && nuevaPagina <= totalPaginas) {
      paginacion.pageNumber = nuevaPagina;
      cargarProductos();
    }
  }

  function cambiarTamanoPagina() {
    paginacion.pageNumber = 1;
    cargarProductos();
  }

  function mostrarNotificacion(tipo, mensaje, accion = null) {
    notifModal = { visible: true, tipo, mensaje, accion };
  }

  function cerrarModalNotif() {
    notifModal = { visible: false, tipo: "", mensaje: "", accion: null };
  }

  function ejecutarAccionConfirmada() {
    if (notifModal.accion) notifModal.accion();
  }

  function cerrarModalEditar() {
    modalEditarVisible = false;
    productoEditando = { id: 0, name: "", unitPrice: 0, unitsInStock: 0, profilePictureBase64: null };
    previewProductoEdicion = null;
    erroresEdicion = {};
  }

  // ─── VALIDACIONES INPUTS ──────────────────────────────────────────────────
  function formatearNombre(e) {
    let valor = e.target.value;
    valor = valor.replace(/^\s+/, ''); // Evita espacios al inicio
    valor = valor.replace(/\s{2,}/g, ' '); // Máximo un espacio consecutivo
    valor = valor.toUpperCase(); // Forzar mayúsculas
    
    nuevoProducto.name = valor;
    e.target.value = valor;
    erroresValidacion.name = null;
  }

  function formatearNombreEdit(e) {
    let valor = e.target.value;
    valor = valor.replace(/^\s+/, ''); // Evita espacios al inicio
    valor = valor.replace(/\s{2,}/g, ' '); // Máximo un espacio consecutivo
    valor = valor.toUpperCase(); // Forzar mayúsculas
    
    productoEditando.name = valor;
    e.target.value = valor;
    erroresEdicion.name = null;
  }

  function bloquearE(e) {
    if (['e', 'E', '+', '-'].includes(e.key)) e.preventDefault();
    const partes = e.target.value.split('.');
    const enteros = partes[0] || '';
    const decimales = partes[1] || '';
    if (enteros.length >= 6 && !['Backspace', 'Delete', 'ArrowLeft', 'ArrowRight', 'Tab', '.'].includes(e.key)) e.preventDefault();
    if (decimales.length >= 2 && !['Backspace', 'Delete', 'ArrowLeft', 'ArrowRight', 'Tab'].includes(e.key) && partes.length > 1) e.preventDefault();
  }

  function bloquearDecimales(e) {
    if (['e', 'E', '+', '-', '.', ','].includes(e.key)) e.preventDefault();
  }

  function limitarValor(valor, max) {
    if (!valor && valor !== 0) return null;
    if (valor > max) return max;
    if (valor < 0) return 0;
    if (max === 999999.99) return Math.round(valor * 100) / 100;
    return Math.floor(valor);
  }

  // ─── API CRUD ─────────────────────────────────────────────────────────────

  // CARGAR
  async function cargarProductos() {
  if (!buscando) loading = true;
  try {
    const token = localStorage.getItem("token");
    const params = new URLSearchParams({
      PageNumber:      paginacion.pageNumber,
      PageSize:        paginacion.pageSize,
      OrderDescending: false,
      OrderBy:         'id',
      SearchField:     campoBusqueda  // ✅ siempre presente, dinámico
    });
    if (filtroBusqueda) params.append("SearchTerm", filtroBusqueda);
    const res = await fetch(`https://localhost:7176/api/products?${params.toString()}`, {
      headers: { 'accept': 'application/json', 'Authorization': `Bearer ${token}` }
    });
    if (!res.ok) throw new Error("Error al obtener datos");
    const data = await res.json();
    productos               = data.items;
    paginacion.totalCount   = data.totalCount;
    paginacion.totalPages   = data.totalPages;
    paginacion.hasPreviousPage = data.hasPreviousPage;
    paginacion.hasNextPage     = data.hasNextPage;
  } catch (error) {
    console.error(error);
    mostrarNotificacion("error", "No se pudieron cargar los productos.");
  } finally {
    loading  = false;
    buscando = false;
  }
}
  // CREAR
  async function crearProducto() {
    erroresValidacion = {};
    if (!nuevoProducto.name || nuevoProducto.name.trim() === "") erroresValidacion.name = "El nombre es obligatorio.";
    if (nuevoProducto.unitPrice === null || nuevoProducto.unitPrice < 0) erroresValidacion.unitPrice = "Ingresa un precio válido.";
    if (nuevoProducto.unitsInStock === null || nuevoProducto.unitsInStock < 0) erroresValidacion.unitsInStock = "Ingresa un stock válido.";
    if (Object.keys(erroresValidacion).length > 0) return;

    loading = true;
    erroresValidacion = {};
    try {
      const token = localStorage.getItem("token");
      const payload = {
        name: nuevoProducto.name.trim(),
        unitsInStock: nuevoProducto.unitsInStock,
        unitPrice: nuevoProducto.unitPrice,
        profilePictureBase64: nuevoProducto.profilePictureBase64
      };

      const res = await fetch(`https://localhost:7176/CreateProduct`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', 'Authorization': `Bearer ${token}` },
        body: JSON.stringify(payload)
      });

      if (res.ok || res.status === 201) {
        mostrarNotificacion("exito", "Producto creado exitosamente");
        nuevoProducto = { name: "", unitPrice: null, unitsInStock: null, profilePictureBase64: null };
        limpiarImagenProducto();
        cargarProductos();
      } else {
        // Mismo manejo que Vue: res.text() → JSON.parse manual
        const errorText = await res.text();
        try {
          const errorJson = JSON.parse(errorText);
          if (errorJson.errors && Array.isArray(errorJson.errors)) {
            const nameError = errorJson.errors.find(e => e.propertyName === 'Name');
            if (nameError) {
              erroresValidacion = { ...erroresValidacion, name: nameError.errorMessage };
              return;
            }
          }
          mostrarNotificacion("error", errorJson.detail || "Error al crear producto");
        } catch {
          mostrarNotificacion("error", "Error desconocido: " + errorText);
        }
      }
    } catch (error) {
      mostrarNotificacion("error", error.message || "Error de conexión");
    } finally {
      loading = false;
    }
  }

  // PREPARAR EDICIÓN
  async function prepararEdicion(producto) {
    loadingData = true;
    modalEditarVisible = true;
    previewProductoEdicion = null;

    // 1. Pre-cargar datos locales (incluida imagen) para respuesta inmediata
    productoEditando = {
      id: producto.id,
      name: producto.name,
      unitsInStock: producto.unitsInStock,
      unitPrice: producto.unitPrice,
      profilePictureBase64: producto.profilePictureBase64
    };

    try {
      const token = localStorage.getItem("token");
      const res = await fetch(`https://localhost:7176/GetProductById/${producto.id}`, {
        headers: { 'Authorization': `Bearer ${token}` }
      });
      if (res.ok) {
        const data = await res.json();
        // 2. Sincronizar con datos frescos del servidor
        // Lee 'profilePicture' (nombre C#) O 'profilePictureBase64'; si null, mantiene la imagen local
        productoEditando = {
          id: data.id,
          name: data.name,
          unitsInStock: data.unitsInStock,
          unitPrice: data.unitPrice,
          profilePictureBase64: data.profilePicture || data.profilePictureBase64 || producto.profilePictureBase64
        };
      } else {
        mostrarNotificacion("error", "Error al sincronizar datos, se usan locales.");
      }
    } catch {
      mostrarNotificacion("error", "Error de conexión, editando datos locales.");
    } finally {
      loadingData = false;
    }
  }

  // GUARDAR EDICIÓN
  async function guardarEdicion() {
    erroresEdicion = {};
    if (!productoEditando.name || productoEditando.name.trim() === "") erroresEdicion.name = "El nombre es obligatorio.";
    if (Object.keys(erroresEdicion).length > 0) return;

    loading = true;
    try {
      const token = localStorage.getItem("token");
      // Solo envía profilePictureBase64 si el usuario seleccionó una nueva imagen (previewProductoEdicion)
      const payload = {
        productId: productoEditando.id,
        name: productoEditando.name.trim(),
        unitsInStock: productoEditando.unitsInStock,
        unitPrice: productoEditando.unitPrice,
        profilePictureBase64: previewProductoEdicion ? productoEditando.profilePictureBase64 : null
      };

      const res = await fetch(`https://localhost:7176/UpdateProduct/${productoEditando.id}`, {
        method: 'PUT',
        headers: { 'Content-Type': 'application/json', 'Authorization': `Bearer ${token}` },
        body: JSON.stringify(payload)
      });

      if (res.ok) {
        cerrarModalEditar();
        mostrarNotificacion("exito", "Producto actualizado correctamente");
        cargarProductos();
      } else {
        mostrarNotificacion("error", "Error al actualizar.");
      }
    } catch {
      mostrarNotificacion("error", "Error de conexión.");
    } finally {
      loading = false;
    }
  }

  // ELIMINAR
  function confirmarEliminacion(id) {
    mostrarNotificacion("confirmacion", `¿Eliminar producto ID: ${id}?`, () => eliminarProducto(id));
  }

  async function eliminarProducto(id) {
    cerrarModalNotif();
    try {
      const token = localStorage.getItem("token");
      const res = await fetch(`https://localhost:7176/DeleteProduct/${id}`, {
        method: 'DELETE',
        headers: { 'Authorization': `Bearer ${token}` }
      });
      if (res.ok) {
        mostrarNotificacion("exito", "Producto eliminado");
        cargarProductos();
      } else {
        mostrarNotificacion("error", "Error al eliminar.");
      }
    } catch {
      mostrarNotificacion("error", "Error de conexión.");
    }
  }
</script>

<!-- ─── MODAL NOTIFICACIÓN ─────────────────────────────────────────────────── -->
{#if notifModal.visible}
  <div class="overlay" onclick={(e) => { if (e.target === e.currentTarget) cerrarModalNotif(); }}>
    <div class="modal modal-sm">
      <div class="modal-head {notifModal.tipo === 'error' || notifModal.tipo === 'confirmacion' ? 'danger' : 'success'}">
        <h3>
          {#if notifModal.tipo === 'exito'}✔ ¡Éxito!
          {:else if notifModal.tipo === 'confirmacion'}? Confirmar
          {:else}⚠ Atención{/if}
        </h3>
        <button onclick={cerrarModalNotif}>✕</button>
      </div>
      <div class="modal-body center">
        <p class="confirm-text">{notifModal.mensaje}</p>
      </div>
      <div class="modal-footer">
        {#if notifModal.tipo === 'confirmacion'}
          <button class="btn-danger" onclick={ejecutarAccionConfirmada} disabled={loading}>Sí, Confirmar</button>
          <button class="btn-sec" onclick={cerrarModalNotif}>Cancelar</button>
        {:else}
          <button class="btn-primary" onclick={cerrarModalNotif}>Entendido</button>
        {/if}
      </div>
    </div>
  </div>
{/if}

<!-- ─── PÁGINA PRINCIPAL ───────────────────────────────────────────────────── -->
<div class="page">
  <h2 class="page-title">Gestión de Productos</h2>

  <!-- FORMULARIO CREAR -->
  <div class="card">
    <div class="card-head">
      <span class="card-head-label">// nuevo producto</span>
      <h3 class="card-head-title">Registrar producto</h3>
    </div>
    <div class="card-body">
      <form onsubmit={(e) => { e.preventDefault(); crearProducto(); }}>
        <div class="grid" style="grid-template-columns: 2fr 1fr 1fr;">

          <div class="field">
            <label>Nombre del producto</label>
            <input
              bind:value={nuevoProducto.name}
              maxlength="40"
              class:err={erroresValidacion.name}
              placeholder="EJ: TECLADO MECÁNICO"
              dir="ltr"
              oninput={formatearNombre}
            />
            {#if erroresValidacion.name}<p class="field-err">⚠ {erroresValidacion.name}</p>{/if}
          </div>

          <div class="field">
            <label>Precio Unitario</label>
            <input
              bind:value={nuevoProducto.unitPrice}
              type="number" step="0.01" min="0" max="999999.99"
              class:err={erroresValidacion.unitPrice}
              placeholder="0.00"
              dir="rtl"
              onkeydown={bloquearE}
              oninput={e => {
                nuevoProducto.unitPrice = limitarValor(+e.target.value, 999999.99);
                erroresValidacion.unitPrice = null;
              }}
            />
            {#if erroresValidacion.unitPrice}<p class="field-err">⚠ {erroresValidacion.unitPrice}</p>{/if}
          </div>

          <div class="field">
            <label>Stock Inicial</label>
            <input
              bind:value={nuevoProducto.unitsInStock}
              type="number" min="0" max="32767"
              class:err={erroresValidacion.unitsInStock}
              placeholder="0"
              dir="rtl"
              onkeydown={bloquearDecimales}
              oninput={e => {
                nuevoProducto.unitsInStock = limitarValor(+e.target.value, 32767);
                erroresValidacion.unitsInStock = null;
              }}
            />
            {#if erroresValidacion.unitsInStock}<p class="field-err">⚠ {erroresValidacion.unitsInStock}</p>{/if}
          </div>

        </div>

        <!-- IMAGEN NUEVO PRODUCTO -->
        <div class="imagen-section">
          <label class="imagen-label">Imagen del Producto</label>
          <div class="imagen-row">
            <div class="imagen-input-wrap">
              <input
                type="file"
                accept="image/png, image/jpeg, image/jpg, image/gif, image/webp"
                onchange={seleccionarImagenProducto}
                bind:this={inputImagenProducto}
              />
              <small class="text-muted">Formatos: JPG, PNG, GIF, WebP (Máx 5MB)</small>
            </div>
            <div class="imagen-preview">
              {#if previewProducto}
                <img src={previewProducto} alt="Preview" class="preview-img" />
                <button type="button" class="btn-danger-sm" onclick={limpiarImagenProducto}>✕ Limpiar</button>
              {:else}
                <span class="sin-imagen">Sin imagen seleccionada</span>
              {/if}
            </div>
          </div>
        </div>

        <div class="form-footer">
          <button type="submit" class="btn-primary" disabled={loading}>
            {#if loading}<span class="spinner"></span> Procesando...
            {:else}+ Crear producto{/if}
          </button>
        </div>
      </form>
    </div>
  </div>

  <!-- BUSCADOR -->
<div class="card">
  <div class="card-body">
    <div class="search-row">
      <div class="field field-select">
        <label>Buscar por</label>
        <select value={campoBusqueda} onchange={cambiarCampo}>
          <option value="name">Nombre</option>
          <option value="id">ID</option>
        </select>
      </div>
      <div class="field field-input">
        <label>
          Término
          {#if buscando}<span class="searching">buscando...</span>{/if}
        </label>
        <input
          value={filtroBusqueda}
          oninput={handleBusqueda}
          placeholder={campoBusqueda === 'id' ? 'Ej: 1, 12, 100...' : 'Ej: Chai, Teclado...'}
        />
      </div>
    </div>
  </div>
</div>

  <!-- TABLA -->
  <div class="card">
    <div class="card-head row-between">
      <div>
        <span class="card-head-label">// lista</span>
        <h3 class="card-head-title">Productos <span class="count">{paginacion.totalCount}</span></h3>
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
            <th>Foto</th>
            <th class="text-right">ID</th>
            <th>Nombre</th>
            <th class="text-right">Precio</th>
            <th class="text-right">Stock</th>
            <th class="text-right">Total ($)</th>
            <th>Estado</th>
            <th>Acciones</th>
          </tr>
        </thead>
        <tbody>
          {#if buscando}
            <tr><td colspan="8" class="empty">Buscando productos...</td></tr>
          {:else if productos.length === 0}
            <tr><td colspan="8" class="empty">No se encontraron productos.</td></tr>
          {:else}
            {#each productos as p}
              <tr>
                <td>
                  {#if p.profilePictureBase64}
                    <img src={obtenerUrlImagen(p.profilePictureBase64)} alt="Foto" class="producto-avatar" />
                  {:else}
                    <div class="avatar-placeholder">📦</div>
                  {/if}
                </td>
                <td class="mono text-right">{p.id}</td>
                <td class="bold">{p.name}</td>
                <td class="mono text-right">${p.unitPrice ? p.unitPrice.toFixed(2) : '0.00'}</td>
                <td class="mono text-right">{p.unitsInStock}</td>
                <td class="mono text-muted text-right">${p.totalValue ? p.totalValue.toFixed(2) : '0.00'}</td>
                <td>
                  {#if p.isLowStock}
                    <span class="badge badge-debt">Bajo Stock</span>
                  {:else}
                    <span class="badge badge-ok">Normal</span>
                  {/if}
                </td>
                <td>
                  <div class="actions">
                    <button class="btn-edit" onclick={() => prepararEdicion(p)} disabled={loading}>✎ Editar</button>
                    <button class="btn-del" onclick={() => confirmarEliminacion(p.id)} disabled={loading}>✕ Eliminar</button>
                  </div>
                </td>
              </tr>
            {/each}
          {/if}
        </tbody>
      </table>
    </div>

    {#if totalPaginas > 1 && !buscando}
      <div class="pagination">
        <span class="pag-info">Página <strong>{paginacion.pageNumber}</strong> de <strong>{totalPaginas}</strong></span>
        <div class="pag-btns">
          <button onclick={() => irAPagina(1)} disabled={paginacion.pageNumber === 1}>«</button>
          <button onclick={() => cambiarPagina(-1)} disabled={paginacion.pageNumber === 1}>‹</button>
          {#each paginasVisibles as p}
            <button class:active={p === paginacion.pageNumber} onclick={() => irAPagina(p)}>{p}</button>
          {/each}
          <button onclick={() => cambiarPagina(1)} disabled={paginacion.pageNumber >= totalPaginas}>›</button>
          <button onclick={() => irAPagina(totalPaginas)} disabled={paginacion.pageNumber === totalPaginas}>»</button>
        </div>
      </div>
    {/if}
  </div>
</div>

<!-- ─── MODAL EDITAR ───────────────────────────────────────────────────────── -->
{#if modalEditarVisible}
  <div class="overlay" onclick={(e) => { if (e.target === e.currentTarget) cerrarModalEditar(); }}>
    <div class="modal">
      <div class="modal-head">
        <h3>✎ Editar producto</h3>
        <button onclick={cerrarModalEditar}>✕</button>
      </div>

      <div class="modal-body">
        {#if loadingData}
          <div class="loading-center">Cargando datos del producto...</div>
        {:else}
          <div class="grid">
            <div class="field full">
              <label>ID (no editable)</label>
              <input value={productoEditando.id} disabled class="disabled-input" />
            </div>

            <div class="field full">
              <label>Nombre del producto</label>
              <input
                bind:value={productoEditando.name}
                maxlength="40"
                class:err={erroresEdicion.name}
                dir="ltr"
                oninput={formatearNombreEdit}
              />
              {#if erroresEdicion.name}<p class="field-err">⚠ {erroresEdicion.name}</p>{/if}
            </div>

            <div class="field">
              <label>Precio Unitario</label>
              <input
                bind:value={productoEditando.unitPrice}
                type="number" step="0.01" min="0" max="999999.99"
                dir="rtl"
                onkeydown={bloquearE}
                oninput={e => { productoEditando.unitPrice = limitarValor(+e.target.value, 999999.99); }}
              />
            </div>

            <div class="field">
              <label>Stock</label>
              <input
                bind:value={productoEditando.unitsInStock}
                type="number" min="0" max="32767"
                dir="rtl"
                onkeydown={bloquearDecimales}
                oninput={e => { productoEditando.unitsInStock = limitarValor(+e.target.value, 32767); }}
              />
            </div>
          </div>

          <!-- IMAGEN EDICIÓN -->
          <div class="imagen-section">
            <label class="imagen-label">Actualizar Imagen</label>
            <div class="imagen-row">
              <div class="imagen-input-wrap">
                <input
                  type="file"
                  accept="image/png, image/jpeg, image/jpg, image/gif, image/webp"
                  onchange={seleccionarImagenProductoEdicion}
                  bind:this={inputImagenProductoEdicion}
                />
                <small class="text-muted">Dejar vacío para mantener actual</small>
              </div>
              <div class="imagen-preview">
                {#if previewProductoEdicion}
                  <img src={previewProductoEdicion} alt="Preview" class="preview-img" />
                  <button type="button" class="btn-danger-sm" onclick={limpiarImagenProductoEdicion}>✕ Limpiar</button>
                {:else if productoEditando.profilePictureBase64}
                  <img src={obtenerUrlImagen(productoEditando.profilePictureBase64)} alt="Actual" class="preview-img" />
                  <small class="text-muted">Imagen Actual</small>
                {:else}
                  <span class="sin-imagen">Sin imagen</span>
                {/if}
              </div>
            </div>
          </div>

          <div class="modal-footer">
            <button class="btn-primary" onclick={guardarEdicion} disabled={loading || loadingData}>
              {#if loading}<span class="spinner"></span> Guardando...
              {:else}Guardar cambios{/if}
            </button>
            <button class="btn-sec" onclick={cerrarModalEditar}>Cancelar</button>
          </div>
        {/if}
      </div>
    </div>
  </div>
{/if}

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

  /* ── Grid formulario ── */
  .grid { display: grid; grid-template-columns: 1fr 1fr; gap: 16px; }
  .full { grid-column: 1 / -1; }

  /* ── Campos ── */
  .field { display: flex; flex-direction: column; gap: 5px; }
  .field label { font-size: 11px; font-weight: 600; letter-spacing: 1px; text-transform: uppercase; color: #666; }
  .field input, .field select {
    height: 44px; border: 1.5px solid #ddd; background: #fafafa;
    font-family: 'Syne', sans-serif; font-size: 14px; color: #0d0d0d;
    padding: 0 12px; outline: none; transition: border-color 0.15s;
  }
  .field input:focus, .field select:focus { border-color: #0d0d0d; background: #fff; }
  .field input.err { border-color: #e53e3e; }
  .field-err { font-size: 12px; color: #e53e3e; font-family: 'Space Mono', monospace; margin-top: 2px; }
  .disabled-input { background: #f0f0f0 !important; color: #999 !important; cursor: not-allowed; }
  .searching { font-style: italic; font-size: 10px; color: #0d0d0d; text-transform: lowercase; margin-left: 5px; }
  .text-muted { color: #888; font-size: 12px; }

  /* ── Imagen ── */
  .imagen-section { margin-top: 20px; padding: 16px; background: #fafafa; border: 1px solid #e8e3da; }
  .imagen-label { font-size: 11px; font-weight: 600; letter-spacing: 1px; text-transform: uppercase; color: #666; display: block; margin-bottom: 12px; }
  .imagen-row { display: flex; gap: 20px; align-items: flex-start; flex-wrap: wrap; }
  .imagen-input-wrap { display: flex; flex-direction: column; gap: 6px; flex: 1; min-width: 200px; }
  .imagen-input-wrap input[type="file"] { border: 1.5px solid #ddd; background: #fff; padding: 8px; font-size: 13px; }
  .imagen-preview { display: flex; flex-direction: column; align-items: center; gap: 8px; min-width: 120px; }
  .preview-img { width: 120px; height: 120px; object-fit: cover; border: 2px solid #0d0d0d; }
  .sin-imagen { font-size: 12px; color: #999; font-style: italic; }
  .producto-avatar { width: 44px; height: 44px; object-fit: cover; border: 2px solid #0d0d0d; }
  .avatar-placeholder { width: 44px; height: 44px; background: #f0ede6; display: flex; align-items: center; justify-content: center; font-size: 20px; border: 1px solid #ddd; }

  /* ── Form footer ── */
  .form-footer { margin-top: 20px; display: flex; justify-content: flex-end; }

  /* ── Botones ── */
  .btn-primary { background: #0d0d0d; color: #e8ff47; border: none; font-family: 'Space Mono', monospace; font-size: 12px; font-weight: 700; letter-spacing: 1px; padding: 12px 24px; cursor: pointer; text-transform: uppercase; transition: background 0.15s; }
  .btn-primary:hover:not(:disabled) { background: #222; }
  .btn-primary:disabled { opacity: 0.5; cursor: not-allowed; }
  .btn-sec { background: #f0ede6; color: #0d0d0d; border: 1px solid #ddd; font-family: 'Space Mono', monospace; font-size: 12px; padding: 12px 20px; cursor: pointer; }
  .btn-danger { background: #c0392b; color: #fff; border: none; font-family: 'Space Mono', monospace; font-size: 12px; font-weight: 700; padding: 12px 20px; cursor: pointer; }
  .btn-danger:disabled { opacity: 0.5; }
  .btn-danger-sm { background: #c0392b; color: #fff; border: none; font-size: 11px; font-weight: 700; padding: 5px 10px; cursor: pointer; font-family: 'Space Mono', monospace; }
  .btn-danger-sm:hover { background: #a93226; }

  /* ── Tabla ── */
  table { width: 100%; border-collapse: collapse; }
  thead tr { background: #0d0d0d; }
  thead th { padding: 12px 16px; text-align: left; font-family: 'Space Mono', monospace; font-size: 10px; font-weight: 700; color: #e8ff47; letter-spacing: 1px; text-transform: uppercase; }
  tbody tr { border-bottom: 1px solid #f0ede6; transition: background 0.1s; }
  tbody tr:hover { background: #faf9f6; }
  tbody td { padding: 12px 16px; font-size: 13px; color: #333; }
  .bold { font-weight: 700; color: #0d0d0d; font-size: 13px; }
  .mono { font-family: 'Space Mono', monospace; font-size: 12px; }
  .text-right { text-align: right; }
  .empty { text-align: center; padding: 40px !important; color: #999; font-style: italic; }

  /* ── Badges ── */
  .badge { font-family: 'Space Mono', monospace; font-size: 10px; font-weight: 700; letter-spacing: 0.5px; padding: 3px 8px; text-transform: uppercase; }
  .badge-ok { background: #f0ede6; color: #0d0d0d; border: 1px solid #ddd; }
  .badge-debt { background: #c0392b; color: #fff; }

  /* ── Acciones ── */
  .actions { display: flex; gap: 6px; }
  .btn-edit { background: #ff9500; color: #fff; border: none; padding: 6px 12px; font-size: 11px; font-weight: 700; cursor: pointer; font-family: 'Space Mono', monospace; transition: background 0.15s; }
  .btn-edit:hover:not(:disabled) { background: #e07e00; }
  .btn-del { background: #0d0d0d; color: #fff; border: none; padding: 6px 12px; font-size: 11px; font-weight: 700; cursor: pointer; font-family: 'Space Mono', monospace; transition: background 0.15s; }
  .btn-del:hover:not(:disabled) { background: #333; }
  .btn-edit:disabled, .btn-del:disabled { opacity: 0.4; cursor: not-allowed; }

  /* ── Paginación ── */
  .pagination { display: flex; align-items: center; justify-content: space-between; padding: 14px 22px; border-top: 1px solid #f0ede6; }
  .pag-info { font-size: 12px; color: #999; font-family: 'Space Mono', monospace; }
  .pag-btns { display: flex; gap: 4px; }
  .pag-btns button { width: 32px; height: 32px; border: 1.5px solid #ddd; background: #fff; font-family: 'Space Mono', monospace; font-size: 12px; cursor: pointer; transition: all 0.1s; }
  .pag-btns button:hover:not(:disabled) { border-color: #0d0d0d; }
  .pag-btns button.active { background: #0d0d0d; color: #e8ff47; border-color: #0d0d0d; }
  .pag-btns button:disabled { opacity: 0.3; cursor: not-allowed; }

  /* ── Page size ── */
  .page-size-wrap { display: flex; align-items: center; gap: 8px; }
  .page-size-wrap label { font-size: 11px; color: #ccc; font-family: 'Space Mono', monospace; }
  .page-size-wrap select { background: rgba(255,255,255,0.1); color: #fff; border: 1px solid rgba(255,255,255,0.2); padding: 4px 8px; font-family: 'Space Mono', monospace; font-size: 12px; }

  /* ── Modal overlay ── */
  .overlay { position: fixed; inset: 0; background: rgba(0,0,0,0.6); display: flex; align-items: center; justify-content: center; z-index: 1000; }
  .modal { background: #fff; width: 100%; max-width: 640px; max-height: 90vh; overflow-y: auto; border: 1px solid #e8e3da; }
  .modal-sm { max-width: 400px; }
  .modal-head { display: flex; align-items: center; justify-content: space-between; padding: 18px 22px; background: #0d0d0d; }
  .modal-head h3 { font-size: 14px; font-weight: 700; color: #fff; }
  .modal-head.danger { background: #c0392b; }
  .modal-head.success { background: #27ae60; }
  .modal-head button { background: none; border: none; color: #fff; font-size: 16px; cursor: pointer; }
  .modal-body { padding: 22px; }
  .modal-body.center { text-align: center; }
  .modal-footer { display: flex; gap: 10px; padding: 16px 0 0 0; justify-content: flex-end; }
  .loading-center { text-align: center; padding: 40px; font-family: 'Space Mono', monospace; color: #999; }

  /* ── Spinner ── */
  .spinner { display: inline-block; width: 12px; height: 12px; border: 2px solid #e8ff47; border-top-color: transparent; border-radius: 50%; animation: spin 0.6s linear infinite; vertical-align: middle; margin-right: 6px; }
  @keyframes spin { to { transform: rotate(360deg); } }

  /* ── Confirmación ── */
  .confirm-text { font-size: 16px; font-weight: 700; margin-bottom: 8px; }
  .search-row   { display: flex; gap: 12px; align-items: flex-end; }
.field-select { flex: 0 0 160px; }
.field-input  { flex: 1; }
</style>