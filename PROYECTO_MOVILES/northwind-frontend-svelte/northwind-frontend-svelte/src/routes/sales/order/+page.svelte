<script>
  import { onMount, onDestroy } from 'svelte';
  import { goto } from '$app/navigation';

  const ApiBaseUrl = 'https://localhost:7176';

// ─── ESTADO: ENCABEZADO ───────────────────────────────────────────────────
let proximoIdVenta = $state(null); // ✅ TE FALTABA ESTA LÍNEA
let fechaActual = $state('Sincronizando reloj...'); 
let intervaloReloj = null;

  // ─── ESTADO: CLIENTE ──────────────────────────────────────────────────────
  let cliente = $state({ id: null, name: '', currentBalance: 0 });

  // ─── ESTADO: ENVÍO ────────────────────────────────────────────────────────
  let shipAddress = $state('');
  let shipCity = $state('');
  let shipCountry = $state('');
  let shipPostalCode = $state('');

  // ─── ESTADO: BÚSQUEDA DE CLIENTES ─────────────────────────────────────────
  let modalClientesVisible = $state(false);
  let clienteSearch = $state('');
  let clienteSearchField = $state('name');
  let clientesEncontrados = $state([]);
  let paginacionClientes = $state({ pageNumber: 1, pageSize: 7, totalPages: 1 });
  let loadingClientes = $state(false);
  let debounceClientes = null;

  // ─── ESTADO: BÚSQUEDA DE PRODUCTOS ────────────────────────────────────────
  let modalProductosVisible = $state(false);
  let productoSearch = $state('');
  let productoSearchField = $state('name');
  let productosEncontrados = $state([]);
  let paginacionProductos = $state({ pageNumber: 1, pageSize: 7, totalPages: 1 });
  let loadingProductos = $state(false);
  let debounceProductos = null;

  // ─── ESTADO: DETALLE (CARRITO) E IMPUESTOS ────────────────────────────────
  let detalleFactura = $state([]);
  let porcentajeIva = $state(0); // 0, 12, o 15
  
  // ─── ESTADO: GENERAL ──────────────────────────────────────────────────────
  let saving = $state(false);
  let notifModal = $state({ visible: false, tipo: 'error', mensaje: '', submensaje: '' });

  // ─── COMPUTED ($derived) ──────────────────────────────────────────────────
  let subtotal = $derived(detalleFactura.reduce((sum, item) => sum + (item.cantidad * item.precioUnitario), 0));
  let montoIva = $derived(subtotal * (porcentajeIva / 100));
  let totalPagar = $derived(subtotal + montoIva);

  let erroresEnvio = $state({
  shipAddress: null,
  shipCity: null,
  shipCountry: null,
  shipPostalCode: null
});

  // ─── CICLO DE VIDA ────────────────────────────────────────────────────────
  onMount(() => {
    cargarProximoId();
    cargarFechaServidor();
  });

  // ─── MÉTODOS: INICIALIZACIÓN Y LIMPIEZA ───────────────────────────────────
  async function cargarProximoId() {
    try {
      const token = localStorage.getItem('token');
      const res = await fetch(`${ApiBaseUrl}/api/orders/last-id`, {
        headers: { Authorization: `Bearer ${token}` }
      });
      if (res.ok) {
        const data = await res.json();
        proximoIdVenta = (data.lastId || data.id || 0) + 1;
      }
    } catch {
      proximoIdVenta = '—';
    }
  }

  // ─── MÉTODOS: INICIALIZACIÓN Y LIMPIEZA ───────────────────────────────────
async function cargarFechaServidor() {
  let tiempoBase = new Date(); // Local como respaldo (fallback)

  try {
    const token = localStorage.getItem('token');
    const res = await fetch(`${ApiBaseUrl}/api/server-time`, {
      headers: { Authorization: `Bearer ${token}` }
    });
    
    if (res.ok) {
      const data = await res.json();
      tiempoBase = new Date(data.serverTime || data.dateTime || data.now);
    }
  } catch {
    // Si la API falla, usará la hora local de la computadora silenciosamente
  }

  // Pintar la hora inmediatamente para no esperar 1 segundo
  fechaActual = tiempoBase.toLocaleString('es-EC');

  // Iniciar el reloj para que corra los segundos
  intervaloReloj = setInterval(() => {
    tiempoBase = new Date(tiempoBase.getTime() + 1000);
    fechaActual = tiempoBase.toLocaleString('es-EC');
  }, 1000);
}

  function mostrarError(mensaje) {
  // Detectar mensaje de stock insuficiente del backend
  const stockRegex = /cantidad\s+\d+\s+de\s+\w+\s+no\s+suficiente\s+para\s+producto\s+(\d+)/i;
  const match = mensaje.match(stockRegex);

  if (match) {
    const idProducto = match[1];
    const producto = detalleFactura.find(d => String(d.productId) === String(idProducto));
    const nombre = producto ? `"${producto.descripcion}"` : `#${idProducto}`;
    notifModal = {
      visible: true,
      tipo: 'stock',
      mensaje: `El producto ${nombre} no tiene suficiente stock disponible.`,
      submensaje: 'Por favor, reduce la cantidad o elimínalo y elige otro producto.'
    };
  } else {
    notifModal = { visible: true, tipo: 'error', mensaje, submensaje: '' };
  }
}

  function limpiarTodo() {
    cliente = { id: null, name: '', currentBalance: 0 };
    detalleFactura = [];
    shipAddress = '';
    shipCity = '';
    shipCountry = '';
    shipPostalCode = '';
    porcentajeIva = 0;
    cargarProximoId();
  }

  // ─── MÉTODOS: CLIENTES ────────────────────────────────────────────────────
  function abrirModalClientes() {
    clienteSearch = '';
    buscarClientesAPI(true);
    modalClientesVisible = true;
  }

  function buscarClientesAPI(resetPage = false) {
    if (resetPage) paginacionClientes.pageNumber = 1;
    loadingClientes = true;
    clearTimeout(debounceClientes);
    
    debounceClientes = setTimeout(async () => {
      try {
        const token = localStorage.getItem('token');
        const params = new URLSearchParams({
  PageNumber:      paginacionClientes.pageNumber,
  PageSize:        paginacionClientes.pageSize,
  OrderDescending: false,
  SearchField:     clienteSearchField  // ✅ siempre presente
});

if (clienteSearch.trim()) params.append('SearchTerm', clienteSearch.trim());

        const res = await fetch(`${ApiBaseUrl}/api/customers?${params}`, {
          headers: { Authorization: `Bearer ${token}` }
        });
        const data = await res.json();
        clientesEncontrados = data.customers || [];
        paginacionClientes.totalPages = Math.ceil((data.totalRecords || data.totalCount || 1) / paginacionClientes.pageSize) || 1;
      } catch (e) {
        clientesEncontrados = [];
      } finally {
        loadingClientes = false;
      }
    }, 300);
  }

  function cambiarPaginaClientes(delta) {
    const nueva = paginacionClientes.pageNumber + delta;
    if (nueva > 0 && nueva <= paginacionClientes.totalPages) {
      paginacionClientes.pageNumber = nueva;
      buscarClientesAPI(false);
    }
  }

  // Sanitiza: un solo espacio entre caracteres, sin espacios al inicio
function sanitizarConEspacio(valor, maxLen) {
  return valor
    .replace(/\s{2,}/g, ' ')   // múltiples espacios → uno solo
    .slice(0, maxLen);          // límite de caracteres
}

// Sanitiza: sin espacios permitidos
function sanitizarSinEspacio(valor, maxLen) {
  return valor
    .replace(/\s/g, '')         // elimina cualquier espacio
    .slice(0, maxLen);
}

  function seleccionarCliente(c) {
    cliente = { id: c.id, name: c.name, currentBalance: c.currentBalance };
    modalClientesVisible = false;
  }

  // ─── MÉTODOS: PRODUCTOS ───────────────────────────────────────────────────
  function abrirModalProductos() {
    productoSearch = '';
    buscarProductosAPI(true);
    modalProductosVisible = true;
  }

  function buscarProductosAPI(resetPage = false) {
    if (resetPage) paginacionProductos.pageNumber = 1;
    loadingProductos = true;
    clearTimeout(debounceProductos);
    
    debounceProductos = setTimeout(async () => {
      try {
        const token = localStorage.getItem('token');
        const params = new URLSearchParams({
  PageNumber:      paginacionProductos.pageNumber,
  PageSize:        paginacionProductos.pageSize,
  OrderDescending: false,
  SearchField:     productoSearchField  // ✅ siempre presente
});

if (productoSearch.trim()) params.append('SearchTerm', productoSearch.trim());

        const res = await fetch(`${ApiBaseUrl}/api/products?${params}`, {
          headers: { Authorization: `Bearer ${token}` }
        });
        const data = await res.json();
        paginacionProductos.totalPages = data.totalPages || 1;

        productosEncontrados = (data.items || []).map(p => {
          const enCarrito = detalleFactura.find(d => d.productId === p.id);
          const cantidadEnCarrito = enCarrito ? enCarrito.cantidad : 0;
          return {
            ...p,
            stockCalculado: p.unitsInStock - cantidadEnCarrito,
            enCarrito: !!enCarrito,
          };
        });
      } catch (e) {
        productosEncontrados = [];
      } finally {
        loadingProductos = false;
      }
    }, 300);
  }

  function cambiarPaginaProductos(delta) {
    const nueva = paginacionProductos.pageNumber + delta;
    if (nueva > 0 && nueva <= paginacionProductos.totalPages) {
      paginacionProductos.pageNumber = nueva;
      buscarProductosAPI(false);
    }
  }

  // ─── MÉTODOS: DETALLE DEL CARRITO ─────────────────────────────────────────
  function agregarDirecto(p) {
    if (p.stockCalculado <= 0) return;
    
    const existente = detalleFactura.find(d => d.productId === p.id);
    if (existente) return;

    detalleFactura.push({
      productId: p.id,
      descripcion: p.name,
      precioUnitario: p.unitPrice,
      cantidad: 1,
      cantidadTemp: 1,
      stockMax: p.unitsInStock,
      cantidadError: null,
      editando: false,
    });

    p.enCarrito = true;
    p.stockCalculado--;
  }

  function activarEdicion(item) {
    item.editando = true;
    item.cantidadTemp = item.cantidad;
    item.cantidadError = null;
  }

  function validarCantidadEnVivo(item) {
    const val = item.cantidadTemp;
    if (val === '' || val === null || val === undefined) { item.cantidadError = 'Ingresa cantidad.'; return; }
    
    const num = parseInt(val);
    if (isNaN(num)) { item.cantidadError = 'Solo números.'; return; }
    if (num < 1) { item.cantidadError = 'Mínimo 1.'; return; }
    if (num > item.stockMax) { item.cantidadError = `Máx disponible: ${item.stockMax}.`; return; }
    
    item.cantidadError = null;
  }

  function confirmarCantidad(item) {
    if (item.cantidadError) return;
    const num = parseInt(item.cantidadTemp);
    if (!isNaN(num) && num >= 1 && num <= item.stockMax) {
      item.cantidad = num;
    } else {
      item.cantidadTemp = item.cantidad;
      item.cantidadError = null;
    }
    item.editando = false;
  }

  function actualizarCantidad(item, delta) {
    const nueva = item.cantidad + delta;
    if (nueva < 1 || nueva > item.stockMax) return;
    item.cantidad = nueva;
    item.cantidadTemp = nueva;
    item.cantidadError = null;
  }

  function eliminarProducto(index) {
    detalleFactura.splice(index, 1);
  }

  // ─── MÉTODOS: GUARDAR ─────────────────────────────────────────────────────
  async function guardarFactura() {
  if (!cliente.id || detalleFactura.length === 0) return;

  // Limpiar errores previos
  erroresEnvio = { shipAddress: null, shipCity: null, shipCountry: null, shipPostalCode: null };

  saving = true;
  try {
    const token = localStorage.getItem('token');
    const payload = {
      customerId:     cliente.id,
      shipAddress:    shipAddress,
      shipCity:       shipCity,
      shipCountry:    shipCountry,
      shipPostalCode: shipPostalCode,
      iva:            porcentajeIva,
      orderDetails:   detalleFactura.map(d => ({
        productId: d.productId,
        unitPrice: d.precioUnitario,
        quantity:  d.cantidad,
      }))
    };

    const res = await fetch(`${ApiBaseUrl}/CreateOrder`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${token}` },
      body: JSON.stringify(payload),
    });

    if (!res.ok) {
      const err = await res.json();

      // ── Errores de validación por campo (FluentValidation) ────────
      if (err.errors) {
        const lista = Array.isArray(err.errors)
          ? err.errors
          : Object.entries(err.errors).flatMap(([prop, msgs]) =>
              (Array.isArray(msgs) ? msgs : [msgs]).map(msg => ({
                propertyName: prop,
                errorMessage: typeof msg === 'string' ? msg : msg.errorMessage ?? String(msg)
              }))
            );

        let hayErrorCampo = false;

        lista.forEach(e => {
          const prop = (e.propertyName || '').toLowerCase();
          if (prop.includes('shipaddress')) {
            erroresEnvio.shipAddress = e.errorMessage;
            hayErrorCampo = true;
          } else if (prop.includes('shipcity')) {
            erroresEnvio.shipCity = e.errorMessage;
            hayErrorCampo = true;
          } else if (prop.includes('shipcountry')) {
            erroresEnvio.shipCountry = e.errorMessage;
            hayErrorCampo = true;
          } else if (prop.includes('shippostal')) {
            erroresEnvio.shipPostalCode = e.errorMessage;
            hayErrorCampo = true;
          }
        });

        // Si hubo errores de campo, no abrir modal
        if (hayErrorCampo) return;

        // Si los errors no mapearon a ningún campo conocido, mostrar modal
        const mensajeGenerico = lista.map(e => e.errorMessage).filter(Boolean).join('\n');
        if (mensajeGenerico) throw new Error(mensajeGenerico);
        return;
      }

      // ── Otros errores (stock insuficiente, cliente inválido, etc.) ─
      const msg = err.message || err.detail || 'Error al crear la orden';
      throw new Error(msg);
    }

    const data = await res.json();
    goto(`/sales/invoice/${data.id || ''}`);

  } catch (e) {
    mostrarError(e.message);
  } finally {
    saving = false;
  }
}

// ─── LIMPIEZA AL DESMONTAR EL COMPONENTE ──────────────────────────────────
onDestroy(() => {
  if (intervaloReloj) clearInterval(intervaloReloj);
});
</script>

{#if notifModal.visible}
  <div class="overlay" onclick={(e) => { if (e.target === e.currentTarget) notifModal.visible = false; }}>
    <div class="modal modal-sm">
      <div class="modal-head {notifModal.tipo === 'stock' ? 'warning' : 'danger'}">
        <h3>{notifModal.tipo === 'stock' ? '📦 Stock agotado' : '⚠ Atención'}</h3>
        <button onclick={() => notifModal.visible = false}>✕</button>
      </div>
      <div class="modal-body center">
        <p class="confirm-text">{notifModal.mensaje}</p>
        {#if notifModal.submensaje}
          <p class="confirm-sub" style="margin-top: 8px;">{notifModal.submensaje}</p>
        {/if}
      </div>
      <div class="modal-footer">
        <button class="btn-sec" onclick={() => notifModal.visible = false}>Entendido</button>
      </div>
    </div>
  </div>
{/if}

<div class="page">

  <div class="sale-header card">
    <div class="sale-header-content">
      <div>
        <h2 class="page-title" style="margin-bottom: 5px;">Nueva Venta</h2>
        <span class="sale-date">FECHA: {fechaActual}</span>
      </div>
      <div class="sale-id">
        ORDEN #{proximoIdVenta || '----'}
      </div>
    </div>
  </div>

  <div class="card">
    <div class="card-head row-between">
      <div>
        <span class="card-head-label">// facturación</span>
        <h3 class="card-head-title">Datos del Cliente</h3>
      </div>
      <button class="btn-sec" onclick={abrirModalClientes}>Buscar Cliente</button>
    </div>
    
    <div class="card-body">
      {#if cliente.id}
        <div class="client-selected-box">
          <div class="client-avatar">{cliente.name.charAt(0).toUpperCase()}</div>
          <div class="client-info">
            <span class="bold" style="font-size: 16px;">{cliente.name}</span>
            <span class="mono text-muted">ID: {cliente.id}</span>
          </div>
          <div class="client-balance">
            <span class="mono text-muted">Saldo Disponible</span>
            <span class="bold" style="color: #6a7a00; font-size: 16px;">${cliente.currentBalance.toFixed(2)}</span>
          </div>
        </div>
      {:else}
        <div class="empty" style="padding: 20px !important;">Seleccione un cliente para iniciar la orden...</div>
      {/if}

      <div class="separator"></div>

      <span class="card-head-label" style="margin-bottom: 10px; color:#999;">// información de envío</span>
      <div class="grid" style="grid-template-columns: repeat(4, 1fr);">

  <!-- Dirección: máx 50 chars, un espacio entre caracteres -->
  <div class="field">
    <label>Dirección de Envío</label>
    <input
      bind:value={shipAddress}
      placeholder="Ej: Av. Principal 123"
      maxlength="50"
      oninput={(e) => { shipAddress = sanitizarConEspacio(e.target.value, 50); e.target.value = shipAddress; erroresEnvio.shipAddress = null; }}
      class:input-error={erroresEnvio.shipAddress}
    />
    <span class="field-hint">{shipAddress.length}/50</span>
    {#if erroresEnvio.shipAddress}
      <span class="field-err">{erroresEnvio.shipAddress}</span>
    {/if}
  </div>

  <!-- Ciudad: máx 15 chars, un espacio entre caracteres -->
  <div class="field">
    <label>Ciudad</label>
    <input
      bind:value={shipCity}
      placeholder="Ej: Quito"
      maxlength="15"
      oninput={(e) => { shipCity = sanitizarConEspacio(e.target.value, 15); e.target.value = shipCity; erroresEnvio.shipCity = null; }}
      class:input-error={erroresEnvio.shipCity}
    />
    <span class="field-hint">{shipCity.length}/15</span>
    {#if erroresEnvio.shipCity}
      <span class="field-err">{erroresEnvio.shipCity}</span>
    {/if}
  </div>

  <!-- País: máx 15 chars, un espacio entre caracteres -->
  <div class="field">
    <label>País</label>
    <input
      bind:value={shipCountry}
      placeholder="Ej: Ecuador"
      maxlength="15"
      oninput={(e) => { shipCountry = sanitizarConEspacio(e.target.value, 15); e.target.value = shipCountry; erroresEnvio.shipCountry = null; }}
      class:input-error={erroresEnvio.shipCountry}
    />
    <span class="field-hint">{shipCountry.length}/15</span>
    {#if erroresEnvio.shipCountry}
      <span class="field-err">{erroresEnvio.shipCountry}</span>
    {/if}
  </div>

  <!-- Código Postal: máx 10 chars, sin espacios -->
  <div class="field">
    <label>Código Postal</label>
    <input
      bind:value={shipPostalCode}
      placeholder="Ej: 170101"
      maxlength="10"
      oninput={(e) => { shipPostalCode = sanitizarSinEspacio(e.target.value, 10); e.target.value = shipPostalCode; erroresEnvio.shipPostalCode = null; }}
      class:input-error={erroresEnvio.shipPostalCode}
    />
    <span class="field-hint">{shipPostalCode.length}/10</span>
    {#if erroresEnvio.shipPostalCode}
      <span class="field-err">{erroresEnvio.shipPostalCode}</span>
    {/if}
  </div>

</div>
    </div>
  </div>

  <div class="card">
    <div class="card-head row-between">
      <div>
        <span class="card-head-label">// carrito</span>
        <h3 class="card-head-title">Detalle de Productos</h3>
      </div>
      <button class="btn-primary" onclick={abrirModalProductos} disabled={!cliente.id}>+ Agregar Producto</button>
    </div>

    <div class="card-body no-pad">
      <table>
        <thead>
          <tr>
            <th>ID</th>
            <th>Producto</th>
            <th class="text-right">Precio Unit.</th>
            <th class="text-center">Cantidad</th>
            <th class="text-right">Subtotal</th>
            <th class="text-center">Acciones</th>
          </tr>
        </thead>
        <tbody>
          {#if detalleFactura.length === 0}
            <tr>
              <td colspan="6" class="empty">No hay productos en la orden.<br/><small>{!cliente.id ? 'Seleccione un cliente primero' : ''}</small></td>
            </tr>
          {:else}
            {#each detalleFactura as item, index}
              <tr>
                <td class="mono">{item.productId}</td>
                <td class="bold">{item.descripcion}</td>
                <td class="mono text-right">${item.precioUnitario.toFixed(2)}</td>
                
                <td class="text-center">
                  <div class="qty-control">
                    <button class="qty-btn" onclick={() => actualizarCantidad(item, -1)} disabled={item.cantidad <= 1 || !item.editando}>-</button>
                    <input 
                      type="number" 
                      class="qty-input" 
                      bind:value={item.cantidadTemp}
                      disabled={!item.editando}
                      min="1" max={item.stockMax}
                      oninput={() => validarCantidadEnVivo(item)}
                      onblur={() => confirmarCantidad(item)}
                      onkeyup={(e) => e.key === 'Enter' && confirmarCantidad(item)}
                    />
                    <button class="qty-btn" onclick={() => actualizarCantidad(item, 1)} disabled={item.cantidad >= item.stockMax || !item.editando}>+</button>
                  </div>
                  {#if item.cantidadError}
                    <div class="field-err" style="text-align:center;">{item.cantidadError}</div>
                  {:else}
                    <div class="qty-limit">Máx: {item.stockMax}</div>
                  {/if}
                </td>
                
                <td class="bold text-right">${(item.cantidad * item.precioUnitario).toFixed(2)}</td>
                <td class="text-center">
                  <div class="actions" style="justify-content: center;">
                    {#if !item.editando}
                      <button class="btn-edit" onclick={() => activarEdicion(item)}>Editar</button>
                    {:else}
                      <button class="btn-save" onclick={() => confirmarCantidad(item)} disabled={!!item.cantidadError}>OK</button>
                    {/if}
                    <button class="btn-del" onclick={() => eliminarProducto(index)}>✕</button>
                  </div>
                </td>
              </tr>
            {/each}
          {/if}
        </tbody>
      </table>
    </div>

    <div class="totals-section">
      <div class="totals-info">
        {#if detalleFactura.length > 0}
          <span class="mono text-muted">{detalleFactura.length} Items | {detalleFactura.reduce((s,i)=>s+i.cantidad,0)} Unidades totales</span>
        {/if}
      </div>
      <div class="totals-calc">
        <div class="total-row">
          <span class="mono">Subtotal</span>
          <span class="bold">${subtotal.toFixed(2)}</span>
        </div>
        
        <div class="total-row text-muted" style="align-items: center;">
  <span class="mono d-flex align-items-center">
    IVA
    <select bind:value={porcentajeIva} class="iva-select">
      <option value={0}>0%</option>
      <option value={12}>12%</option>
      <option value={15}>15%</option>
    </select>
  </span>
  <span class="bold">${montoIva.toFixed(2)}</span>
</div>

<div class="total-divider"></div>

<div class="action-buttons-bottom">
  <button class="btn-sec w-100" onclick={limpiarTodo}>LIMPIAR TODO</button>
  
  <button class="btn-primary w-100" onclick={guardarFactura} disabled={saving || detalleFactura.length === 0 || !cliente.id}>
    {saving ? 'PROCESANDO...' : 'FINALIZAR VENTA'}
  </button>
</div>
      </div>
    </div>
  </div>
</div>

{#if modalClientesVisible}
  <div class="overlay" onclick={(e) => { if (e.target === e.currentTarget) modalClientesVisible = false; }}>
    <div class="modal">
      <div class="modal-head">
        <h3>Buscar Cliente</h3>
        <button onclick={() => modalClientesVisible = false}>✕</button>
      </div>
      <div class="modal-body">
        
        <div class="search-bar">
          <select bind:value={clienteSearchField} onchange={() => buscarClientesAPI(true)}>
  <option value="name">Nombre</option>
  <option value="id">ID Cliente</option>
  <option value="cedula">Cédula</option>
  <option value="email">Correo</option>
</select>
          <input 
            bind:value={clienteSearch} 
            oninput={() => buscarClientesAPI(true)} 
            placeholder="Escriba para buscar..."
          />
        </div>

        <div class="table-container" style="max-height: 350px; overflow-y: auto;">
          {#if loadingClientes}
            <div class="empty">Buscando clientes...</div>
          {:else if clientesEncontrados.length === 0}
            <div class="empty">No hay resultados.</div>
          {:else}
            <table>
  <thead>
    <tr>
      <th>ID</th>
      <th>Nombre</th>
      <th>Cédula</th>
      <th>Correo</th>
      <th class="text-right">Saldo</th>
    </tr>
  </thead>
  <tbody>
    {#each clientesEncontrados as c}
      <tr class="clickable-row" onclick={() => seleccionarCliente(c)}>
        <td class="mono">{c.id}</td>
        <td class="bold">{c.name}</td>
        <td class="mono">{c.cedula || '—'}</td>
        <td class="mono email-truncate">{c.email || '—'}</td>
        <td class="mono text-right">${c.currentBalance.toFixed(2)}</td>
      </tr>
    {/each}
  </tbody>
</table>
          {/if}
        </div>

        <div class="pagination mt-15">
          <span class="pag-info">Pág {paginacionClientes.pageNumber} de {paginacionClientes.totalPages}</span>
          <div class="pag-btns">
            <button class="btn-text" onclick={() => cambiarPaginaClientes(-1)} disabled={paginacionClientes.pageNumber === 1}>‹ Ant</button>
            <button class="btn-text" onclick={() => cambiarPaginaClientes(1)} disabled={paginacionClientes.pageNumber >= paginacionClientes.totalPages}>Sig ›</button>
          </div>
        </div>

      </div>
    </div>
  </div>
{/if}

{#if modalProductosVisible}
  <div class="overlay" onclick={(e) => { if (e.target === e.currentTarget) modalProductosVisible = false; }}>
    <div class="modal">
      <div class="modal-head" style="background: #1a1a1a;">
        <h3>Agregar Producto</h3>
        <button onclick={() => modalProductosVisible = false}>✕</button>
      </div>
      <div class="modal-body">
        
        <div class="search-bar">
          <select bind:value={productoSearchField} onchange={() => buscarProductosAPI(true)}>
  <option value="name">Nombre</option>
  <option value="id">ID Prod.</option>
</select>
          <input 
            bind:value={productoSearch} 
            oninput={() => buscarProductosAPI(true)} 
            placeholder="Escriba para buscar..."
          />
        </div>

        <div class="table-container" style="max-height: 350px; overflow-y: auto;">
          {#if loadingProductos}
            <div class="empty">Buscando inventario...</div>
          {:else if productosEncontrados.length === 0}
            <div class="empty">No hay productos disponibles.</div>
          {:else}
            <table>
  <thead>
    <tr>
      <th>ID</th>       <!-- ← NUEVO -->
      <th>Producto</th>
      <th class="text-right">Precio</th>
      <th class="text-center">Disp.</th>
      <th></th>
    </tr>
  </thead>
  <tbody>
    {#each productosEncontrados as p}
      <tr class:out-of-stock={p.stockCalculado <= 0}>
        <td class="mono">{p.id}</td>       <!-- ← NUEVO -->
        <td>
          <div class="bold">{p.name}</div>
        </td>
        <td class="mono text-right">${p.unitPrice.toFixed(2)}</td>
        <td class="text-center">
          <span class="badge {p.stockCalculado <= 0 ? 'badge-debt' : 'badge-ok'}">{p.stockCalculado}</span>
        </td>
        <td class="text-right">
          <button class="btn-save" onclick={() => agregarDirecto(p)} disabled={p.stockCalculado <= 0}>
            {p.stockCalculado <= 0 ? 'Sin Stock' : '+ Agregar'}
          </button>
        </td>
      </tr>
    {/each}
  </tbody>
</table>
          {/if}
        </div>

        <div class="pagination mt-15">
          <span class="pag-info">Pág {paginacionProductos.pageNumber} de {paginacionProductos.totalPages}</span>
          <div class="pag-btns">
            <button class="btn-text" onclick={() => cambiarPaginaProductos(-1)} disabled={paginacionProductos.pageNumber === 1}>‹ Ant</button>
            <button class="btn-text" onclick={() => cambiarPaginaProductos(1)} disabled={paginacionProductos.pageNumber >= paginacionProductos.totalPages}>Sig ›</button>
          </div>
        </div>

      </div>
    </div>
  </div>
{/if}


<style>
  /* ── Base ── */
  .page { display: flex; flex-direction: column; gap: 24px; font-family: 'Syne', sans-serif; }
  .page-title { font-size: 22px; font-weight: 700; color: #0d0d0d; display: flex; align-items: center; gap: 10px; }
  .page-title::before { content: '//'; font-family: 'Space Mono', monospace; color: #e8ff47; background: #0d0d0d; padding: 2px 6px; font-size: 14px; }

  /* ── Sale Header ── */
  .sale-header { border-left: 4px solid #e8ff47; }
  .sale-header-content { display: flex; justify-content: space-between; align-items: center; padding: 20px; }
  .sale-date { font-family: 'Space Mono', monospace; font-size: 11px; color: #666; text-transform: uppercase; }
  .sale-id { background: #0d0d0d; color: #e8ff47; font-family: 'Space Mono', monospace; font-size: 14px; font-weight: 700; padding: 6px 14px; letter-spacing: 1px; }

  /* ── Card ── */
  .card { background: #fff; border: 1px solid #e8e3da; }
  .card-head { padding: 18px 22px; border-bottom: 1px solid #e8e3da; background: #0d0d0d; }
  .card-head.row-between { display: flex; align-items: center; justify-content: space-between; }
  .card-head-label { font-family: 'Space Mono', monospace; font-size: 10px; color: #e8ff47; letter-spacing: 1px; display: block; margin-bottom: 2px; }
  .card-head-title { font-size: 14px; font-weight: 700; color: #fff; display: flex; align-items: center; gap: 10px; }
  .card-body { padding: 22px; }
  .card-body.no-pad { padding: 0; }
  .separator { height: 1px; background: #e8e3da; margin: 20px 0; }

  /* ── Grid & Fields ── */
  .grid { display: grid; gap: 16px; }
  .field { display: flex; flex-direction: column; gap: 5px; }
  /* Etiqueta de formulario más oscura */
  .field label { font-size: 11px; font-weight: 700; letter-spacing: 1px; text-transform: uppercase; color: #111; }
  .field input, .field select { height: 40px; border: 1px solid #ddd; background: #fafafa; font-family: 'Syne', sans-serif; font-size: 13px; color: #0d0d0d; padding: 0 12px; outline: none; transition: border-color 0.15s; }
  .field input:focus, .field select:focus { border-color: #0d0d0d; background: #fff; }
  .field-err { font-size: 10px; color: #e53e3e; font-family: 'Space Mono', monospace; margin-top: 4px; }

  /* ── Client Selected Box ── */
  .client-selected-box { display: flex; align-items: center; gap: 16px; background: #fafafa; border: 1px solid #e8e3da; padding: 15px 20px; }
  .client-avatar { width: 40px; height: 40px; background: #0d0d0d; color: #e8ff47; font-family: 'Space Mono', monospace; font-size: 16px; font-weight: 700; display: flex; align-items: center; justify-content: center; }
  .client-info { flex: 1; display: flex; flex-direction: column; gap: 2px; }
  .client-balance { display: flex; flex-direction: column; align-items: flex-end; gap: 2px; }

  /* ── Botones ── */
  .btn-primary { background: #0d0d0d; color: #e8ff47; border: none; font-family: 'Space Mono', monospace; font-size: 11px; font-weight: 700; letter-spacing: 1px; padding: 10px 20px; cursor: pointer; text-transform: uppercase; transition: background 0.15s; }
  .btn-primary:hover:not(:disabled) { background: #222; }
  .btn-primary:disabled { opacity: 0.5; cursor: not-allowed; }
  .btn-sec { background: #f0ede6; color: #0d0d0d; border: 1px solid #ddd; font-family: 'Space Mono', monospace; font-size: 11px; font-weight: 700; text-transform: uppercase; padding: 10px 20px; cursor: pointer; transition: background 0.15s; }
  .btn-sec:hover { background: #e0d9ce; }
  .w-100 { width: 100%; }
  .action-buttons-bottom { display: flex; gap: 10px; margin-top: 15px; }

  /* ── Tabla ── */
  table { width: 100%; border-collapse: collapse; }
  thead tr { background: #fafafa; border-bottom: 1px solid #ddd; }
  /* Encabezados de tabla más oscuros y legibles */
  thead th { padding: 12px 16px; text-align: left; font-family: 'Space Mono', monospace; font-size: 11px; font-weight: 700; color: #111; letter-spacing: 1px; text-transform: uppercase; }
  tbody tr { border-bottom: 1px solid #f0ede6; transition: background 0.1s; }
  tbody tr:hover { background: #faf9f6; }
  .clickable-row { cursor: pointer; }
  .clickable-row:hover { background: #f0ede6; }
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
  .btn-del  { background: #c0392b; color: #fff; border: none; padding: 6px 12px; font-size: 10px; font-weight: 700; cursor: pointer; font-family: 'Space Mono', monospace; }
  .btn-save { background: #0d0d0d; color: #e8ff47; border: none; padding: 6px 12px; font-size: 10px; font-weight: 700; cursor: pointer; font-family: 'Space Mono', monospace; text-transform: uppercase;}
  .btn-save:disabled { opacity: 0.4; cursor: not-allowed; }

  /* ── Cantidad (Qty Control) ── */
  .qty-control { display: inline-flex; align-items: center; border: 1px solid #ddd; background: #fff; height: 32px;}
  .qty-btn { width: 28px; height: 100%; background: #fafafa; border: none; font-size: 14px; font-weight: 700; cursor: pointer; color: #666;}
  .qty-btn:hover:not(:disabled) { background: #eee; color: #000; }
  .qty-btn:disabled { opacity: 0.3; cursor: not-allowed; }
  .qty-input { width: 40px; height: 100%; border: none; border-left: 1px solid #ddd; border-right: 1px solid #ddd; text-align: center; font-family: 'Space Mono', monospace; font-size: 12px; font-weight: 700; padding: 0;}
  .qty-input:disabled { background: #fafafa; color: #888; }
  .qty-input::-webkit-outer-spin-button, .qty-input::-webkit-inner-spin-button { -webkit-appearance: none; margin: 0; }
  .qty-limit { font-family: 'Space Mono', monospace; font-size: 9px; color: #999; margin-top: 4px; }

  /* ── Badges ── */
  .badge { font-family: 'Space Mono', monospace; font-size: 10px; font-weight: 700; letter-spacing: 0.5px; padding: 3px 8px; text-transform: uppercase; }
  .badge-ok   { background: #e8ff47; color: #0d0d0d; }
  .badge-debt { background: #f0ede6; color: #999; text-decoration: line-through;}
  .out-of-stock { opacity: 0.5; background: #fafafa; }

  /* ── Totals Section ── */
  .totals-section { display: flex; justify-content: space-between; align-items: flex-end; padding: 20px 22px; background: #fafafa; border-top: 1px solid #e8e3da; }
  .totals-info { flex: 1; }
  .totals-calc { width: 290px; display: flex; flex-direction: column; gap: 8px; }
  .total-row { display: flex; justify-content: space-between; font-size: 13px; }
  .total-divider { height: 1px; background: #ddd; margin: 4px 0; }
  .grand-total { font-family: 'Space Mono', monospace; font-size: 18px; font-weight: 700; color: #0d0d0d; }
  
  /* Select de IVA */
  .iva-select { padding: 2px 4px; font-family: 'Space Mono', monospace; font-size: 11px; border: 1px solid #ddd; outline: none; margin-left: 10px; border-radius: 4px;}

  /* ── Search Modals ── */
  .search-bar { display: flex; gap: 10px; margin-bottom: 15px; }
  .search-bar select { width: 120px; border: 1px solid #ddd; padding: 8px; font-family: 'Syne', sans-serif; font-size: 12px; outline: none;}
  .search-bar input { flex: 1; border: 1px solid #ddd; padding: 8px 12px; font-family: 'Syne', sans-serif; font-size: 13px; outline: none; }
  .search-bar input:focus, .search-bar select:focus { border-color: #0d0d0d; }
  .table-container { border: 1px solid #e8e3da; }

  /* ── Modal overlay & Paginacion modals ── */
  .overlay { position: fixed; inset: 0; background: rgba(0,0,0,0.6); display: flex; align-items: center; justify-content: center; z-index: 1000; }
  .modal { background: #fff; width: 100%; max-width: 640px; max-height: 90vh; overflow-y: auto; border: 1px solid #e8e3da; display: flex; flex-direction: column;}
  .modal-sm { max-width: 400px; }
  .modal-head { display: flex; align-items: center; justify-content: space-between; padding: 15px 20px; background: #0d0d0d; }
  .modal-head h3 { font-size: 14px; font-weight: 700; color: #fff; margin:0;}
  .modal-head.danger { background: #c0392b; }
  .modal-head button { background: none; border: none; color: #fff; font-size: 16px; cursor: pointer; }
  .modal-body { padding: 20px; flex:1; }
  .modal-footer { display: flex; gap: 10px; padding: 15px 20px; border-top: 1px solid #f0ede6; justify-content: flex-end; background: #fafafa;}
  
  .mt-15 { margin-top: 15px; }
  .pagination { display: flex; align-items: center; justify-content: space-between; padding: 10px 0; }
  .pag-info { font-size: 11px; color: #999; font-family: 'Space Mono', monospace; }
  .pag-btns { display: flex; gap: 8px; }
  .btn-text { background: none; border: none; font-family: 'Space Mono', monospace; font-size: 11px; font-weight: 700; color: #0d0d0d; cursor: pointer; padding: 4px 8px; }
  .btn-text:hover:not(:disabled) { background: #f0ede6; }
  .btn-text:disabled { opacity: 0.3; cursor: not-allowed; }

  .modal-head.warning { background: #e67e22; }
.confirm-sub { font-size: 12px; color: #777; font-family: 'Space Mono', monospace; }
.modal-body.center { text-align: center; padding: 24px 22px; }
.email-truncate {
  max-width: 160px;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}
.input-error { border-color: #e53e3e !important; background: #fff5f5 !important; }
.field-hint { font-family: 'Space Mono', monospace; font-size: 9px; color: #bbb; text-align: right; margin-top: 2px; }
.input-error { border-color: #e53e3e !important; background: #fff5f5 !important; }
</style>