<!-- ARCHIVO: src/routes/admin/clientes/+page.svelte -->
<script>
  import { onMount } from 'svelte';

  // ── Estado ────────────────────────────────────────────────────
  let clientes    = $state([]);
  let loading     = $state(false);
  let loadingData = $state(false);
  let buscando    = $state(false);
  let filtroBusqueda = $state('');
  let campoBusqueda   = $state('name');
  let searchTimeout  = null;

  let paginacion = $state({ pageNumber: 1, pageSize: 10, totalRecords: 0 });

  // Campos completos igual que Vue
  let nuevoCliente = $state({
    id: '', name: '', currentBalance: 0,
    email: '', cedula: '', password: '',
    address: '', phone: '', birthDate: '',
    profilePictureBase64: null
  });
  let erroresValidacion = $state({});
  let previewCliente = $state(null);

  let clienteEditando = $state({
    id: '', name: '', currentBalance: 0,
    email: '', cedula: '', password: '',
    address: '', phone: '', birthDate: '',
    profilePictureBase64: null
  });
  let erroresEdicion = $state({});
  let previewClienteEdicion = $state(null);

  let mostrarPassword     = $state(false);
  let mostrarPasswordEdit = $state(false);

  let modalEditarVisible = $state(false);
  
  // Fecha máxima permitida (Ayer)
  let fechaMaxNacimiento = $state('');

  // ── Modal de notificación / confirmación ──────────────────────
  let notifModal = $state({ visible: false, tipo: '', mensaje: '', accion: null });

  function mostrarNotificacion(tipo, mensaje, accion = null) {
    notifModal = { visible: true, tipo, mensaje, accion };
  }
  function cerrarModalNotif() {
    notifModal = { ...notifModal, visible: false, accion: null };
  }
  function ejecutarAccionConfirmada() {
    if (notifModal.accion) notifModal.accion();
  }
  function formatearId(e) {
    // Reemplaza todo lo que no sea una letra del alfabeto inglés
    let valor = e.target.value.replace(/[^a-zA-Z]/g, '');
    valor = valor.toUpperCase();
    
    nuevoCliente.id = valor;
    e.target.value = valor;
    erroresValidacion = { ...erroresValidacion, Id: null };
  }

  // ── Computed ──────────────────────────────────────────────────
  let totalPaginas = $derived(
    (paginacion.totalRecords && paginacion.pageSize)
      ? Math.ceil(paginacion.totalRecords / paginacion.pageSize)
      : 1
  );

  let paginasVisibles = $derived((() => {
    const range = 2, current = paginacion.pageNumber, total = totalPaginas;
    let start = Math.max(1, current - range);
    let end   = Math.min(total, current + range);
    if (end - start + 1 < 5 && total >= 5) {
      if (start === 1) end = 5; else if (end === total) start = total - 4;
    }
    const pages = [];
    for (let i = start; i <= end; i++) pages.push(i);
    return pages;
  })());

  // ── Validaciones de entrada ───────────────────────────────────

  function bloquearEspacio(e) {
    if (e.key === ' ') e.preventDefault();
  }

  function limpiarEspacios(e) {
    e.target.value = e.target.value.replace(/\s/g, '');
    return e.target.value;
  }

  function filtrarSoloNumeros(e, objeto, campo, max) {
    let valor = e.target.value.replace(/\D/g, '');
    if (valor.length > max) valor = valor.slice(0, max);
    objeto[campo] = valor;
    e.target.value = valor;
    const key = campo.charAt(0).toUpperCase() + campo.slice(1);
    erroresValidacion = { ...erroresValidacion, [key]: null };
  }

  function filtrarSoloNumerosEdit(e, campo, max) {
    let valor = e.target.value.replace(/\D/g, '');
    if (valor.length > max) valor = valor.slice(0, max);
    clienteEditando[campo] = valor;
    e.target.value = valor;
    const key = campo.charAt(0).toUpperCase() + campo.slice(1);
    erroresEdicion = { ...erroresEdicion, [key]: null };
  }

  // Formatea el nombre: Letras, max 1 espacio consecutivo, mayúsculas
  function formatearNombre(e, objeto, campo) {
    let valor = e.target.value.replace(/[^a-zA-ZáéíóúÁÉÍÓÚñÑ\s]/g, '');
    valor = valor.replace(/^\s+/, ''); // Evita espacio inicial
    valor = valor.replace(/\s{2,}/g, ' '); // Reduce múltiples espacios a uno
    valor = valor.toUpperCase();
    
    objeto[campo] = valor;
    e.target.value = valor;
    const key = campo.charAt(0).toUpperCase() + campo.slice(1);
    erroresValidacion = { ...erroresValidacion, [key]: null };
  }

  function formatearNombreEdit(e, campo) {
    let valor = e.target.value.replace(/[^a-zA-ZáéíóúÁÉÍÓÚñÑ\s]/g, '');
    valor = valor.replace(/^\s+/, ''); 
    valor = valor.replace(/\s{2,}/g, ' '); 
    valor = valor.toUpperCase();
    
    clienteEditando[campo] = valor;
    e.target.value = valor;
    const key = campo.charAt(0).toUpperCase() + campo.slice(1);
    erroresEdicion = { ...erroresEdicion, [key]: null };
  }

  // Formatea la dirección: Evita espacios iniciales y múltiples espacios, pero permite números/símbolos
  function formatearDireccion(e, objeto, campo) {
    let valor = e.target.value;
    valor = valor.replace(/^\s+/, ''); // Evita espacio inicial
    valor = valor.replace(/\s{2,}/g, ' '); // Reduce múltiples espacios a uno
    
    objeto[campo] = valor;
    e.target.value = valor;
  }

  function formatearDireccionEdit(e, campo) {
    let valor = e.target.value;
    valor = valor.replace(/^\s+/, ''); 
    valor = valor.replace(/\s{2,}/g, ' '); 
    
    clienteEditando[campo] = valor;
    e.target.value = valor;
  }

  function validarFormatoEmail(email) {
    const re = /^[a-zA-Z0-9._-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,6}$/;
    return re.test(String(email).toLowerCase());
  }

  // Validación final centralizada
  function validarCamposCliente(cliente) {
    const errors = {};

    if (!cliente.name || cliente.name.trim().length === 0) {
      errors.Name = 'El nombre es requerido.';
    }
    if (!cliente.cedula || cliente.cedula.length !== 10) {
      errors.Cedula = 'La cédula debe tener exactamente 10 números.';
    }
    if (cliente.phone && cliente.phone.length !== 10) {
      errors.Phone = 'El teléfono debe tener exactamente 10 números.';
    }
    if (!validarFormatoEmail(cliente.email)) {
      errors.Email = 'El formato del correo no es válido.';
    }

    return errors;
  }

  function bloquearE(e) {
    if (['e','E','+','-'].includes(e.key)) e.preventDefault();
  }

  function limitarValor(valor, max) {
    if (!valor && valor !== 0) return 0;
    if (valor > max) return max;
    if (valor < 0)  return 0;
    return Math.round(valor * 100) / 100;
  }

  // ── Imagen ────────────────────────────────────────────────────
  function obtenerUrlImagen(base64) {
    if (!base64) return null;
    if (base64.startsWith('data:image')) return base64;
    let mime = 'image/jpeg';
    if (base64.startsWith('iVBORw')) mime = 'image/png';
    else if (base64.startsWith('R0lGOD')) mime = 'image/gif';
    return `data:${mime};base64,${base64}`;
  }

  let inputImagenCliente;
  let inputImagenClienteEdicion;

  function seleccionarImagenCliente(e) {
    const file = e.target.files[0];
    if (!file) return;
    if (file.size > 5 * 1024 * 1024) {
      mostrarNotificacion('error', 'La imagen no debe superar 5MB');
      return;
    }
    const reader = new FileReader();
    reader.onload = (ev) => {
      previewCliente = ev.target.result;
      nuevoCliente.profilePictureBase64 = ev.target.result.split(',')[1];
    };
    reader.readAsDataURL(file);
  }

  function limpiarImagenCliente() {
    previewCliente = null;
    nuevoCliente.profilePictureBase64 = null;
    if (inputImagenCliente) inputImagenCliente.value = '';
  }

  function seleccionarImagenClienteEdicion(e) {
    const file = e.target.files[0];
    if (!file) return;
    if (file.size > 5 * 1024 * 1024) {
      mostrarNotificacion('error', 'La imagen no debe superar 5MB');
      return;
    }
    const reader = new FileReader();
    reader.onload = (ev) => {
      previewClienteEdicion = ev.target.result;
      clienteEditando.profilePictureBase64 = ev.target.result.split(',')[1];
    };
    reader.readAsDataURL(file);
  }

  function limpiarImagenClienteEdicion() {
    previewClienteEdicion = null;
    if (inputImagenClienteEdicion) inputImagenClienteEdicion.value = '';
  }

  // ── Watch filtroBusqueda ──────────────────────────────────────
  $effect(() => {
    const _ = filtroBusqueda;
    if (searchTimeout) clearTimeout(searchTimeout);
    buscando = true;
    searchTimeout = setTimeout(() => {
      paginacion.pageNumber = 1;
      cargarClientes();
    }, 500);
  });

  // ── API ───────────────────────────────────────────────────────
  async function cargarClientes() {
  if (!buscando) loading = true;
  try {
    const token = localStorage.getItem('token');
    const params = new URLSearchParams({
      PageNumber:      paginacion.pageNumber,
      PageSize:        paginacion.pageSize,
      OrderDescending: false,
      SearchField:     campoBusqueda  // ✅ siempre presente, dinámico
    });
    if (filtroBusqueda) params.append('SearchTerm', filtroBusqueda);
    const res = await fetch(`https://localhost:7176/api/customers?${params}`, {
      headers: { accept: 'application/json', Authorization: `Bearer ${token}` }
    });
    if (!res.ok) throw new Error();
    const data = await res.json();
    clientes = data.customers;
    paginacion.totalRecords = data.totalRecords;
  } catch {
    mostrarNotificacion('error', 'No se pudieron cargar los clientes.');
  } finally {
    loading  = false;
    buscando = false;
  }
}

function cambiarCampo(e) {
  campoBusqueda  = e.target.value;
  filtroBusqueda = '';
  paginacion.pageNumber = 1;
  cargarClientes();
}

  function irAPagina(n) {
    if (n === paginacion.pageNumber) return;
    paginacion.pageNumber = n;
    cargarClientes();
  }

  function cambiarPagina(delta) {
    const nueva = paginacion.pageNumber + delta;
    if (nueva > 0 && nueva <= totalPaginas) {
      paginacion.pageNumber = nueva;
      cargarClientes();
    }
  }

  function cambiarTamanoPagina() {
    paginacion.pageNumber = 1;
    cargarClientes();
  }

  async function crearCliente() {
    erroresValidacion = {};

    if (!nuevoCliente.id || !nuevoCliente.name || !nuevoCliente.password) {
      return mostrarNotificacion('error', 'ID, Nombre y Contraseña son obligatorios');
    }

    if (!/^[A-Za-z]{1,10}$/.test(nuevoCliente.id)) {
      erroresValidacion = { ...erroresValidacion, Id: 'El ID solo puede contener letras (máx. 10).' };
      return mostrarNotificacion('error', 'Por favor, verifica el ID ingresado.');
    }

    const erroresFormato = validarCamposCliente(nuevoCliente);
    if (Object.keys(erroresFormato).length > 0) {
      erroresValidacion = erroresFormato;
      loading = false;
      return mostrarNotificacion('error', 'Corrige los errores en el formulario.');
    }

    loading = true;
    try {
      const token = localStorage.getItem('token');
      const fechaEnvio = nuevoCliente.birthDate
        ? new Date(nuevoCliente.birthDate).toISOString()
        : null;

      const payload = {
        id:                    nuevoCliente.id.toUpperCase(),
        name:                  nuevoCliente.name,
        currentBalance:        nuevoCliente.currentBalance || 0,
        email:                 nuevoCliente.email,
        cedula:                nuevoCliente.cedula,
        password:              nuevoCliente.password,
        address:               nuevoCliente.address,
        phone:                 nuevoCliente.phone,
        birthDate:             fechaEnvio,
        profilePictureBase64:  nuevoCliente.profilePictureBase64
      };

      const res = await fetch('https://localhost:7176/CreateCustomer', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${token}` },
        body: JSON.stringify(payload)
      });

      if (res.ok) {
        mostrarNotificacion('exito', 'Cliente creado exitosamente');
        nuevoCliente = {
          id: '', name: '', currentBalance: 0,
          email: '', cedula: '', password: '',
          address: '', phone: '', birthDate: '',
          profilePictureBase64: null
        };
        erroresValidacion = {};
        limpiarImagenCliente();
        cargarClientes();
      } else {
        const errorData = await res.json().catch(() => null);
        if (errorData?.errors && Array.isArray(errorData.errors)) {
          const errs = {};
          errorData.errors.forEach(e => { errs[e.propertyName] = e.errorMessage; });
          erroresValidacion = errs;
          mostrarNotificacion('error', 'Corrige los errores en el formulario.');
        } else {
          mostrarNotificacion('error', errorData?.detail || 'Error al crear cliente.');
        }
      }
    } catch {
      mostrarNotificacion('error', 'Error de conexión con el servidor.');
    } finally {
      loading = false;
    }
  }

  async function prepararEdicion(cliente) {
    loadingData = true;
    erroresEdicion = {};
    previewClienteEdicion = null;
    modalEditarVisible = true;
    try {
      const token = localStorage.getItem('token');
      const res = await fetch(`https://localhost:7176/GetCustomerById/${cliente.id}`, {
        headers: { Authorization: `Bearer ${token}` }
      });
      if (res.ok) {
        const data = await res.json();
        let formattedDate = '';
        if (data.birthDate) formattedDate = data.birthDate.split('T')[0];

        clienteEditando = {
          id:                   data.id,
          name:                 data.name,
          currentBalance:       data.currentBalance,
          email:                data.email,
          cedula:               data.cedula,
          password:             '',
          address:              data.address  || '',
          phone:                data.phone    || '',
          birthDate:            formattedDate,
          profilePictureBase64: data.profilePictureBase64
        };
      } else {
        modalEditarVisible = false;
        mostrarNotificacion('error', 'No se pudo obtener la información del cliente.');
      }
    } catch {
      modalEditarVisible = false;
      mostrarNotificacion('error', 'Error de conexión.');
    } finally {
      loadingData = false;
    }
  }

  function cerrarModalEditar() {
    modalEditarVisible = false;
    clienteEditando = {
      id: '', name: '', currentBalance: 0,
      email: '', cedula: '', password: '',
      address: '', phone: '', birthDate: '',
      profilePictureBase64: null
    };
    previewClienteEdicion = null;
    mostrarPasswordEdit   = false;
    erroresEdicion        = {};
  }

  async function guardarEdicion() {
    erroresEdicion = {};

    const erroresFormato = validarCamposCliente(clienteEditando);
    if (Object.keys(erroresFormato).length > 0) {
      erroresEdicion = erroresFormato;
      loading = false;
      return mostrarNotificacion('error', 'Corrige los errores en el formulario.');
    }

    loading = true;
    try {
      const token = localStorage.getItem('token');
      const fechaEnvio = clienteEditando.birthDate
        ? new Date(clienteEditando.birthDate).toISOString()
        : null;

      const urlId = encodeURIComponent(clienteEditando.id);

      const payload = {
        id:                   clienteEditando.id,
        name:                 clienteEditando.name,
        currentBalance:       clienteEditando.currentBalance,
        email:                clienteEditando.email,
        cedula:               clienteEditando.cedula,
        address:              clienteEditando.address,
        phone:                clienteEditando.phone,
        birthDate:            fechaEnvio,
        profilePictureBase64: previewClienteEdicion
                                ? clienteEditando.profilePictureBase64
                                : null,
        password:             clienteEditando.password && clienteEditando.password.length > 0
                                ? clienteEditando.password
                                : null
      };

      const res = await fetch(`https://localhost:7176/UpdateCustomer/${urlId}`, {
        method: 'PUT',
        headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${token}` },
        body: JSON.stringify(payload)
      });

      if (res.ok) {
        cerrarModalEditar();
        mostrarNotificacion('exito', 'Cliente actualizado correctamente');
        cargarClientes();
      } else {
        const errorData = await res.json().catch(() => null);
        if (errorData?.errors && Array.isArray(errorData.errors)) {
          const errs = {};
          errorData.errors.forEach(e => { errs[e.propertyName] = e.errorMessage; });
          erroresEdicion = errs;
          mostrarNotificacion('error', 'Corrige los errores en el formulario.');
        } else {
          mostrarNotificacion('error', errorData?.detail || 'Error al actualizar cliente.');
        }
      }
    } catch {
      mostrarNotificacion('error', 'Error de conexión.');
    } finally {
      loading = false;
    }
  }

  function confirmarEliminacion(id) {
    mostrarNotificacion(
      'confirmacion',
      `¿Estás seguro de eliminar el cliente ${id}?`,
      () => eliminarCliente(id)
    );
  }

  async function eliminarCliente(id) {
    cerrarModalNotif();
    try {
      const token = localStorage.getItem('token');
      const res = await fetch(`https://localhost:7176/DeleteCustomer/${id}`, {
        method: 'DELETE',
        headers: { Authorization: `Bearer ${token}` }
      });
      if (res.ok) {
        mostrarNotificacion('exito', 'Cliente eliminado correctamente');
        cargarClientes();
      } else {
        mostrarNotificacion('error', 'Error al eliminar cliente.');
      }
    } catch {
      mostrarNotificacion('error', 'Error de conexión.');
    }
  }

  onMount(() => {
    // Calculamos la fecha de ayer para limitar el calendario
    const ayer = new Date();
    ayer.setDate(ayer.getDate() - 1);
    fechaMaxNacimiento = ayer.toISOString().split('T')[0];

    cargarClientes();
  });
</script>

<!-- ══════════════════════════════════════════════════════════════
     MODAL NOTIFICACIÓN / CONFIRMACIÓN
     ══════════════════════════════════════════════════════════════ -->
{#if notifModal.visible}
  <div class="overlay-notif" onclick={(e) => { if (e.target === e.currentTarget) cerrarModalNotif(); }}>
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

<div class="page">

  <h2 class="page-title">Gestión de Clientes</h2>

  <!-- ── FORMULARIO NUEVO CLIENTE ── -->
  <div class="card">
    <div class="card-head">
      <span class="card-head-label">// nuevo cliente</span>
      <h3 class="card-head-title">Registrar cliente</h3>
    </div>
    <div class="card-body">
      <form onsubmit={(e) => { e.preventDefault(); crearCliente(); }}>
        <div class="grid">

          <div class="field">
            <label>ID Cliente <span class="hint-inline">(ej: ALFKI)</span></label>
            <input
              bind:value={nuevoCliente.id}
              maxlength="10"
              class:err={erroresValidacion.Id}
              placeholder="ALFKI"
              onkeydown={bloquearEspacio}
              oninput={formatearId}
            />
            {#if erroresValidacion.Id}<p class="field-err">⚠ {erroresValidacion.Id}</p>{/if}
          </div>

          <div class="field">
            <label>Nombre <span class="hint-inline">(solo letras, 30 max)</span></label>
            <input
              bind:value={nuevoCliente.name}
              maxlength="30"
              class:err={erroresValidacion.Name}
              placeholder="GABRIEL LÓPEZ"
              oninput={e => formatearNombre(e, nuevoCliente, 'name')}
            />
            {#if erroresValidacion.Name}<p class="field-err">⚠ {erroresValidacion.Name}</p>{/if}
          </div>

          <div class="field">
            <label>Cédula <span class="hint-inline">(10 dígitos)</span></label>
            <input
              bind:value={nuevoCliente.cedula}
              maxlength="10"
              inputmode="numeric"
              class:err={erroresValidacion.Cedula}
              placeholder="0912345678"
              oninput={e => filtrarSoloNumeros(e, nuevoCliente, 'cedula', 10)}
            />
            {#if erroresValidacion.Cedula}<p class="field-err">⚠ {erroresValidacion.Cedula}</p>{/if}
          </div>

          <div class="field">
            <label>Correo electrónico</label>
            <input
              bind:value={nuevoCliente.email}
              type="text"
              maxlength="30"
              class:err={erroresValidacion.Email}
              placeholder="cliente@empresa.com"
              onkeydown={bloquearEspacio}
              oninput={e => { nuevoCliente.email = limpiarEspacios(e); erroresValidacion = { ...erroresValidacion, Email: null }; }}
            />
            {#if erroresValidacion.Email}<p class="field-err">⚠ {erroresValidacion.Email}</p>{/if}
          </div>

          <!-- Modificación Dirección Create -->
          <div class="field">
            <label>Dirección</label>
            <input
              bind:value={nuevoCliente.address}
              maxlength="50"
              placeholder="Av. Principal 123"
              oninput={e => formatearDireccion(e, nuevoCliente, 'address')}
            />
          </div>

          <div class="field">
            <label>Teléfono <span class="hint-inline">(10 dígitos)</span></label>
            <input
              bind:value={nuevoCliente.phone}
              maxlength="10"
              inputmode="numeric"
              class:err={erroresValidacion.Phone}
              placeholder="0987654321"
              oninput={e => filtrarSoloNumeros(e, nuevoCliente, 'phone', 10)}
            />
            {#if erroresValidacion.Phone}<p class="field-err">⚠ {erroresValidacion.Phone}</p>{/if}
          </div>

          <div class="field">
            <label>Fecha de nacimiento</label>
            <input
              bind:value={nuevoCliente.birthDate}
              type="date"
              max={fechaMaxNacimiento}
            />
          </div>

          <div class="field">
            <label>Contraseña</label>
            <div class="input-group">
              <input
                bind:value={nuevoCliente.password}
                type={mostrarPassword ? 'text' : 'password'}
                maxlength="30"
                class:err={erroresValidacion.Password}
                placeholder="••••••••"
                onkeydown={bloquearEspacio}
                oninput={e => { nuevoCliente.password = limpiarEspacios(e); erroresValidacion = { ...erroresValidacion, Password: null }; }}
              />
              <button type="button" class="eye-btn" onclick={() => mostrarPassword = !mostrarPassword}>
                {mostrarPassword ? '🙈' : '👁️'}
              </button>
            </div>
            {#if erroresValidacion.Password}<p class="field-err">⚠ {erroresValidacion.Password}</p>{/if}
          </div>

          <div class="field">
            <label>Saldo inicial</label>
            <input
              bind:value={nuevoCliente.currentBalance}
              type="number" step="0.01" min="0" max="999999.99"
              class:err={erroresValidacion.CurrentBalance}
              placeholder="0.00"
              onkeydown={bloquearE}
              oninput={e => { nuevoCliente.currentBalance = limitarValor(+e.target.value, 999999.99); erroresValidacion = { ...erroresValidacion, CurrentBalance: null }; }}
            />
            {#if erroresValidacion.CurrentBalance}<p class="field-err">⚠ {erroresValidacion.CurrentBalance}</p>{/if}
          </div>

          <!-- Foto de perfil -->
          <div class="field full">
            <label>Foto de perfil <span class="hint-inline">(JPG, PNG, GIF — máx. 5MB)</span></label>
            <div class="foto-wrap">
              <div class="foto-input-col">
                <input
                  type="file"
                  accept="image/png, image/jpeg, image/jpg, image/gif"
                  bind:this={inputImagenCliente}
                  onchange={seleccionarImagenCliente}
                />
              </div>
              <div class="foto-preview-col">
                {#if previewCliente}
                  <img src={previewCliente} alt="Preview" class="preview-img" />
                  <button type="button" class="btn-danger btn-sm" onclick={limpiarImagenCliente}>✕ Limpiar</button>
                {:else}
                  <div class="foto-placeholder">Sin imagen seleccionada</div>
                {/if}
              </div>
            </div>
          </div>

        </div>

        <div class="form-footer">
          <button type="submit" class="btn-primary" disabled={loading}>
            {#if loading}<span class="spinner"></span> Procesando...
            {:else}+ Crear cliente{/if}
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
          bind:value={filtroBusqueda}
          placeholder={
            campoBusqueda === 'id'     ? 'Ej: ALFKI, BOLID...'   :
            campoBusqueda === 'cedula' ? 'Ej: 0912345678...'      :
            campoBusqueda === 'email'  ? 'Ej: juan@correo.com...' :
                                        'Ej: Juan, Empresa...'
          }
        />
      </div>
    </div>
  </div>
</div>

  <!-- ── TABLA ── -->
  <div class="card">
    <div class="card-head row-between">
      <div>
        <span class="card-head-label">// lista</span>
        <h3 class="card-head-title">
          Clientes <span class="count">{paginacion.totalRecords}</span>
        </h3>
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
            <th>ID</th>
            <th>Datos</th>
            <th>Cédula</th>
            <th>Saldo</th>
            <th>Acciones</th>
          </tr>
        </thead>
        <tbody>
          {#if buscando}
            <tr>
              <td colspan="6" class="empty">
                <span class="spinner spinner-dark"></span> Buscando clientes...
              </td>
            </tr>
          {:else if clientes.length === 0}
            <tr><td colspan="6" class="empty">No se encontraron clientes.</td></tr>
          {:else}
            {#each clientes as c}
              <tr>
                <td class="td-center">
                  {#if c.profilePictureBase64}
                    <img src={obtenerUrlImagen(c.profilePictureBase64)} alt="Foto" class="cliente-avatar" />
                  {:else}
                    <div class="avatar-placeholder">👤</div>
                  {/if}
                </td>
                <td class="mono">{c.id}</td>
                <td>
                  <span class="bold">{c.name}</span>
                  {#if c.email}<br/><small class="text-muted">{c.email}</small>{/if}
                </td>
                <td class="mono">{c.cedula || 'N/A'}</td>
                <td>
                  {#if c.currentBalance > 0}
                    <span class="badge badge-debt">✕ ${c.currentBalance.toFixed(2)}</span>
                  {:else}
                    <span class="badge badge-ok">✔ Sin deuda</span>
                  {/if}
                </td>
                <td>
                  <div class="actions">
                    <button class="btn-edit" onclick={() => prepararEdicion(c)} disabled={loading}>✎ Editar</button>
                    <button class="btn-del"  onclick={() => confirmarEliminacion(c.id)} disabled={loading}>✕ Eliminar</button>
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
        <span class="pag-info">
          Página <strong>{paginacion.pageNumber}</strong> de <strong>{totalPaginas}</strong>
        </span>
        <div class="pag-btns">
          <button onclick={() => irAPagina(1)}            disabled={paginacion.pageNumber === 1}>«</button>
          <button onclick={() => cambiarPagina(-1)}       disabled={paginacion.pageNumber === 1}>‹</button>
          {#each paginasVisibles as p}
            <button class:active={p === paginacion.pageNumber} onclick={() => irAPagina(p)}>{p}</button>
          {/each}
          <button onclick={() => cambiarPagina(1)}        disabled={paginacion.pageNumber >= totalPaginas}>›</button>
          <button onclick={() => irAPagina(totalPaginas)} disabled={paginacion.pageNumber === totalPaginas}>»</button>
        </div>
      </div>
    {/if}
  </div>

</div>

<!-- ══════════════════════════════════════════════════════════════
     MODAL EDITAR CLIENTE
     ══════════════════════════════════════════════════════════════ -->
{#if modalEditarVisible}
  <div class="overlay" onclick={(e) => { if (e.target === e.currentTarget) cerrarModalEditar(); }}>
    <div class="modal">
      <div class="modal-head">
        <h3>✎ Editar cliente</h3>
        <button onclick={cerrarModalEditar}>✕</button>
      </div>

      <div class="modal-body">
        {#if loadingData}
          <div class="loading-center">
            <span class="spinner spinner-dark"></span> Cargando datos del cliente...
          </div>
        {:else}
          <div class="grid">

            <div class="field full">
              <label>ID (no editable)</label>
              <input value={clienteEditando.id} disabled class="disabled-input" />
            </div>

            <div class="field full">
              <label>Nombre compañía <span class="hint-inline">(solo letras, 30 max)</span></label>
              <input
                bind:value={clienteEditando.name}
                maxlength="30"
                class:err={erroresEdicion.Name}
                oninput={e => formatearNombreEdit(e, 'name')}
              />
              {#if erroresEdicion.Name}<p class="field-err">⚠ {erroresEdicion.Name}</p>{/if}
            </div>

            <div class="field">
              <label>Cédula <span class="hint-inline">(10 dígitos)</span></label>
              <input
                bind:value={clienteEditando.cedula}
                maxlength="10"
                inputmode="numeric"
                class:err={erroresEdicion.Cedula}
                oninput={e => filtrarSoloNumerosEdit(e, 'cedula', 10)}
              />
              {#if erroresEdicion.Cedula}<p class="field-err">⚠ {erroresEdicion.Cedula}</p>{/if}
            </div>

            <div class="field">
              <label>Correo electrónico</label>
              <input
                bind:value={clienteEditando.email}
                type="text"
                maxlength="30"
                class:err={erroresEdicion.Email}
                onkeydown={bloquearEspacio}
                oninput={e => { clienteEditando.email = limpiarEspacios(e); erroresEdicion = { ...erroresEdicion, Email: null }; }}
              />
              {#if erroresEdicion.Email}<p class="field-err">⚠ {erroresEdicion.Email}</p>{/if}
            </div>

            <div class="field">
              <label>Teléfono <span class="hint-inline">(10 dígitos)</span></label>
              <input
                bind:value={clienteEditando.phone}
                maxlength="10"
                inputmode="numeric"
                class:err={erroresEdicion.Phone}
                oninput={e => filtrarSoloNumerosEdit(e, 'phone', 10)}
              />
              {#if erroresEdicion.Phone}<p class="field-err">⚠ {erroresEdicion.Phone}</p>{/if}
            </div>

            <!-- Modificación Dirección Edit -->
            <div class="field">
              <label>Dirección</label>
              <input 
                bind:value={clienteEditando.address} 
                maxlength="50"
                oninput={e => formatearDireccionEdit(e, 'address')}
              />
            </div>

            <div class="field">
              <label>Fecha de nacimiento</label>
              <input 
                bind:value={clienteEditando.birthDate} 
                type="date" 
                max={fechaMaxNacimiento} 
              />
            </div>

            <div class="field">
              <label>Nueva contraseña <span class="hint-inline">(opcional)</span></label>
              <div class="input-group">
                <input
                  bind:value={clienteEditando.password}
                  type={mostrarPasswordEdit ? 'text' : 'password'}
                  maxlength="30"
                  class:err={erroresEdicion.Password}
                  placeholder="Dejar vacío para no cambiar"
                  onkeydown={bloquearEspacio}
                  oninput={e => { clienteEditando.password = limpiarEspacios(e); erroresEdicion = { ...erroresEdicion, Password: null }; }}
                />
                <button type="button" class="eye-btn" onclick={() => mostrarPasswordEdit = !mostrarPasswordEdit}>
                  {mostrarPasswordEdit ? '🙈' : '👁️'}
                </button>
              </div>
              {#if erroresEdicion.Password}<p class="field-err">⚠ {erroresEdicion.Password}</p>{/if}
            </div>

            <div class="field">
              <label>Saldo actual</label>
              <input
                bind:value={clienteEditando.currentBalance}
                type="number" step="0.01" min="0" max="999999.99"
                onkeydown={bloquearE}
                oninput={e => { clienteEditando.currentBalance = limitarValor(+e.target.value, 999999.99); }}
              />
            </div>

            <!-- Foto de perfil edición -->
            <div class="field full">
              <label>Actualizar foto de perfil <span class="hint-inline">(JPG, PNG, GIF)</span></label>
              <div class="foto-wrap">
                <div class="foto-input-col">
                  <input
                    type="file"
                    accept="image/png, image/jpeg, image/jpg, image/gif"
                    bind:this={inputImagenClienteEdicion}
                    onchange={seleccionarImagenClienteEdicion}
                  />
                </div>
                <div class="foto-preview-col">
                  {#if previewClienteEdicion}
                    <img src={previewClienteEdicion} alt="Preview" class="preview-img" />
                    <button type="button" class="btn-danger btn-sm" onclick={limpiarImagenClienteEdicion}>✕ Limpiar</button>
                  {:else if clienteEditando.profilePictureBase64}
                    <img src={obtenerUrlImagen(clienteEditando.profilePictureBase64)} alt="Foto actual" class="preview-img" />
                    <small class="text-muted">Foto actual</small>
                  {:else}
                    <div class="foto-placeholder">Sin imagen</div>
                  {/if}
                </div>
              </div>
            </div>

          </div>

          <div class="modal-footer">
            <button class="btn-primary" onclick={guardarEdicion} disabled={loading || loadingData}>
              {#if loading}<span class="spinner"></span> Guardando...{:else}Guardar cambios{/if}
            </button>
            <button class="btn-sec" onclick={cerrarModalEditar}>Cancelar</button>
          </div>
        {/if}
      </div>
    </div>
  </div>
{/if}

<style>
  /* ── Base ─────────────────────────────────────────────────────── */
  .page { display: flex; flex-direction: column; gap: 24px; font-family: 'Syne', sans-serif; }
  .page-title { font-size: 22px; font-weight: 700; color: #0d0d0d; display: flex; align-items: center; gap: 10px; }
  .page-title::before { content: '//'; font-family: 'Space Mono', monospace; color: #e8ff47; background: #0d0d0d; padding: 2px 6px; font-size: 14px; }

  /* ── Cards ────────────────────────────────────────────────────── */
  .card { background: #fff; border: 1px solid #e8e3da; }
  .card-head { padding: 18px 22px; border-bottom: 1px solid #e8e3da; background: #0d0d0d; }
  .card-head.row-between { display: flex; align-items: center; justify-content: space-between; }
  .card-head-label { font-family: 'Space Mono', monospace; font-size: 10px; color: #e8ff47; letter-spacing: 1px; display: block; margin-bottom: 2px; }
  .card-head-title { font-size: 14px; font-weight: 700; color: #fff; display: flex; align-items: center; gap: 10px; }
  .count { background: #e8ff47; color: #0d0d0d; font-family: 'Space Mono', monospace; font-size: 11px; font-weight: 700; padding: 2px 8px; }
  .card-body { padding: 22px; }
  .card-body.no-pad { padding: 0; }

  /* ── Formulario ───────────────────────────────────────────────── */
  .grid { display: grid; grid-template-columns: 1fr 1fr; gap: 16px; }
  .field { display: flex; flex-direction: column; gap: 5px; }
  .field.full { grid-column: 1 / -1; }
  .field label { font-size: 11px; font-weight: 600; letter-spacing: 1px; text-transform: uppercase; color: #666; }
  .hint-inline { font-size: 10px; color: #aaa; text-transform: none; letter-spacing: 0; font-weight: 400; }
  .field input, .field select {
    height: 44px; border: 1.5px solid #ddd; background: #fafafa;
    font-family: 'Syne', sans-serif; font-size: 14px; color: #0d0d0d;
    padding: 0 12px; outline: none; transition: border-color 0.15s;
  }
  .field input[type="file"] { height: auto; padding: 8px 12px; }
  .field input[type="date"] { padding: 0 12px; }
  .field input:focus { border-color: #0d0d0d; background: #fff; }
  .field input.err { border-color: #e53e3e; }
  .field-err { font-size: 12px; color: #e53e3e; font-family: 'Space Mono', monospace; }
  .disabled-input { background: #f0f0f0 !important; color: #999 !important; cursor: not-allowed; }
  .form-footer { margin-top: 20px; display: flex; justify-content: flex-end; }

  /* ── Input group (password) ───────────────────────────────────── */
  .input-group { display: flex; }
  .input-group input { flex: 1; border-right: none; }
  .eye-btn { width: 44px; height: 44px; border: 1.5px solid #ddd; border-left: none; background: #f0f0f0; cursor: pointer; font-size: 14px; }

  /* ── Foto ─────────────────────────────────────────────────────── */
  .foto-wrap { display: flex; gap: 20px; align-items: flex-start; flex-wrap: wrap; }
  .foto-input-col { flex: 1; min-width: 200px; }
  .foto-preview-col { display: flex; flex-direction: column; align-items: center; gap: 8px; min-width: 120px; }
  .preview-img { width: 120px; height: 120px; object-fit: cover; border: 2px solid #ddd; }
  .foto-placeholder { width: 120px; height: 120px; background: #f0ede6; display: flex; align-items: center; justify-content: center; font-size: 11px; color: #999; font-family: 'Space Mono', monospace; text-align: center; padding: 10px; }
  .text-muted { font-size: 11px; color: #999; }

  /* ── Botones ──────────────────────────────────────────────────── */
  .btn-primary { background: #0d0d0d; color: #e8ff47; border: none; font-family: 'Space Mono', monospace; font-size: 12px; font-weight: 700; letter-spacing: 1px; padding: 12px 24px; cursor: pointer; text-transform: uppercase; display: inline-flex; align-items: center; gap: 8px; }
  .btn-primary:hover:not(:disabled) { background: #222; }
  .btn-primary:disabled { opacity: 0.5; cursor: not-allowed; }
  .btn-sec { background: #f0ede6; color: #0d0d0d; border: 1px solid #ddd; font-family: 'Space Mono', monospace; font-size: 12px; padding: 12px 20px; cursor: pointer; }
  .btn-danger { background: #c0392b; color: #fff; border: none; font-family: 'Space Mono', monospace; font-size: 12px; font-weight: 700; padding: 12px 20px; cursor: pointer; }
  .btn-danger:disabled { opacity: 0.5; cursor: not-allowed; }
  .btn-sm { padding: 6px 12px; font-size: 10px; }

  /* ── Buscador ─────────────────────────────────────────────────── */
  .searching { font-size: 10px; color: #999; font-style: italic; letter-spacing: 0; text-transform: none; font-weight: 400; }

  /* ── Tabla ────────────────────────────────────────────────────── */
  table { width: 100%; border-collapse: collapse; }
  thead tr { background: #0d0d0d; }
  thead th { padding: 12px 16px; text-align: left; font-family: 'Space Mono', monospace; font-size: 10px; font-weight: 700; color: #e8ff47; letter-spacing: 1px; text-transform: uppercase; }
  tbody tr { border-bottom: 1px solid #f0ede6; transition: background 0.1s; }
  tbody tr:hover { background: #faf9f6; }
  tbody td { padding: 12px 16px; font-size: 13px; color: #333; vertical-align: middle; }
  .td-center { text-align: center; }
  .mono { font-family: 'Space Mono', monospace; font-size: 12px; font-weight: 700; color: #0d0d0d; }
  .bold { font-weight: 600; }
  small { font-size: 11px; color: #888; }
  .empty { text-align: center; padding: 40px !important; color: #999; font-style: italic; }

  /* ── Avatar ───────────────────────────────────────────────────── */
  .cliente-avatar { width: 44px; height: 44px; border-radius: 50%; object-fit: cover; border: 2px solid #e8e3da; }
  .avatar-placeholder { width: 44px; height: 44px; border-radius: 50%; background: #f0ede6; display: flex; align-items: center; justify-content: center; font-size: 20px; margin: 0 auto; }

  /* ── Badges ───────────────────────────────────────────────────── */
  .badge { font-family: 'Space Mono', monospace; font-size: 10px; font-weight: 700; padding: 3px 8px; }
  .badge-debt { background: #fff0ee; color: #c0392b; border: 1px solid #f5c6c6; }
  .badge-ok   { background: #f0fff4; color: #276749; border: 1px solid #b2f5c8; }

  /* ── Acciones tabla ───────────────────────────────────────────── */
  .actions { display: flex; gap: 6px; }
  .btn-edit { background: #ff9500; color: #fff; border: none; padding: 6px 12px; font-size: 11px; font-weight: 700; cursor: pointer; font-family: 'Space Mono', monospace; transition: background 0.15s; }
  .btn-edit:hover:not(:disabled) { background: #e07e00; }
  .btn-del  { background: #c0392b; color: #fff; border: none; padding: 6px 12px; font-size: 11px; font-weight: 700; cursor: pointer; font-family: 'Space Mono', monospace; transition: background 0.15s; }
  .btn-del:hover:not(:disabled)  { background: #a93226; }
  .btn-edit:disabled, .btn-del:disabled { opacity: 0.4; cursor: not-allowed; }

  /* ── Page size ────────────────────────────────────────────────── */
  .page-size-wrap { display: flex; align-items: center; gap: 8px; }
  .page-size-wrap label { font-size: 11px; color: #ccc; font-family: 'Space Mono', monospace; }
  .page-size-wrap select { background: rgba(255,255,255,0.1); color: #fff; border: 1px solid rgba(255,255,255,0.2); padding: 4px 8px; font-family: 'Space Mono', monospace; font-size: 12px; }

  /* ── Paginación ───────────────────────────────────────────────── */
  .pagination { display: flex; align-items: center; justify-content: space-between; padding: 14px 22px; border-top: 1px solid #f0ede6; }
  .pag-info { font-size: 12px; color: #999; font-family: 'Space Mono', monospace; }
  .pag-btns { display: flex; gap: 4px; }
  .pag-btns button { width: 32px; height: 32px; border: 1.5px solid #ddd; background: #fff; font-family: 'Space Mono', monospace; font-size: 12px; cursor: pointer; transition: border-color 0.1s; }
  .pag-btns button:hover:not(:disabled) { border-color: #0d0d0d; }
  .pag-btns button.active { background: #0d0d0d; color: #e8ff47; border-color: #0d0d0d; }
  .pag-btns button:disabled { opacity: 0.3; cursor: not-allowed; }

  /* ── Modales ──────────────────────────────────────────────────── */
  .overlay       { position: fixed; inset: 0; background: rgba(0,0,0,0.6); display: flex; align-items: center; justify-content: center; z-index: 1000; }
  .overlay-notif { position: fixed; inset: 0; background: rgba(0,0,0,0.5); display: flex; align-items: center; justify-content: center; z-index: 2000; }
  .modal { background: #fff; width: 100%; max-width: 640px; max-height: 90vh; overflow-y: auto; }
  .modal-sm { max-width: 420px; }
  .modal-head { display: flex; align-items: center; justify-content: space-between; padding: 18px 22px; background: #0d0d0d; }
  .modal-head h3 { font-size: 14px; font-weight: 700; color: #fff; }
  .modal-head.danger  { background: #c0392b; }
  .modal-head.success { background: #276749; }
  .modal-head button  { background: none; border: none; color: #fff; font-size: 16px; cursor: pointer; }
  .modal-body { padding: 22px; }
  .modal-body.center { text-align: center; padding: 28px 22px; }
  .modal-footer { display: flex; gap: 10px; padding: 16px 22px; border-top: 1px solid #f0ede6; justify-content: flex-end; }
  .loading-center { text-align: center; padding: 40px; font-family: 'Space Mono', monospace; color: #999; display: flex; align-items: center; justify-content: center; gap: 12px; }
  .confirm-text { font-size: 15px; font-weight: 700; margin-bottom: 8px; color: #0d0d0d; }

  /* ── Spinner ──────────────────────────────────────────────────── */
  .spinner { display: inline-block; width: 14px; height: 14px; border: 2px solid rgba(232,255,71,0.4); border-top-color: #e8ff47; border-radius: 50%; animation: spin 0.7s linear infinite; vertical-align: middle; }
  .spinner.spinner-dark { border-color: rgba(13,13,13,0.2); border-top-color: #0d0d0d; }
  .search-row   { display: flex; gap: 12px; align-items: flex-end; }
.field-select { flex: 0 0 160px; }
.field-input  { flex: 1; }
  @keyframes spin { to { transform: rotate(360deg); } }
</style>