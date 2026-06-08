<script>
  import { onMount } from 'svelte';
  import { page } from '$app/stores';

  const ApiBaseUrl = 'https://localhost:7176';

  // ─── ESTADO (Svelte 5 Runes) ──────────────────────────────────────────────
  let order = $state(null);
  let loading = $state(true);
  let error = $state(null);

  // ─── COMPUTED ($derived) ──────────────────────────────────────────────────
  let hoy = $derived(new Date().toLocaleDateString('es-EC', { day: '2-digit', month: 'short', year: 'numeric' }));
  
  // 1. Obtenemos el porcentaje de IVA desde el backend (ya no desde la URL)
  let ivaPercent = $derived(order ? Number(order.iva) || 0 : 0);
  
  // 2. Sumamos los subtotales de los productos para tener la base imponible real
  let sumSubtotal = $derived(order ? order.orderDetails.reduce((acc, item) => acc + item.subtotal, 0) : 0);
  
  // 3. Calculamos el valor monetario del IVA basado en el porcentaje histórico de la orden
  let taxAmount = $derived(sumSubtotal * (ivaPercent / 100));
  
  // 4. Calculamos el Total Final Real (Subtotal + IVA)
  let totalPagar = $derived(sumSubtotal + taxAmount);

  // ─── CICLO DE VIDA ────────────────────────────────────────────────────────
  onMount(async () => {
    const orderId = $page.params.id;
    if (orderId) {
      await cargarOrden(orderId);
    } else {
      error = "No se especificó un número de orden.";
      loading = false;
    }
  });

  // ─── MÉTODOS ──────────────────────────────────────────────────────────────
  async function cargarOrden(id) {
    loading = true;
    error = null;
    try {
      const token = localStorage.getItem("token");
      const res = await fetch(`${ApiBaseUrl}/GetOrderById/${id}`, {
        headers: { 'accept': 'application/json', 'Authorization': `Bearer ${token}` }
      });
      if (!res.ok) throw new Error();
      order = await res.json();
    } catch (e) {
      error = "Error al cargar la información de la factura.";
    } finally {
      loading = false;
    }
  }

  // Formato: 27 de abril de 2026, 22:45
  function formatearFechaHora(fechaStr) {
    if (!fechaStr) return '—';
    const d = new Date(fechaStr);
    const fecha = d.toLocaleDateString('es-EC', { day: '2-digit', month: 'long', year: 'numeric' });
    const hora = d.toLocaleTimeString('es-EC', { hour: '2-digit', minute: '2-digit' });
    return `${fecha}, ${hora}`;
  }

  function volverAtras() {
    window.history.back();
  }

  async function generarPDF() {
    if (!order) return;
    const html2pdf = (await import('html2pdf.js')).default;
    const element = document.getElementById('print-area');
    const opt = {
      margin: 0,
      filename: `Factura_NW_${String(order.orderId).padStart(5, '0')}.pdf`,
      image: { type: 'jpeg', quality: 1 },
      html2canvas: { scale: 2, useCORS: true },
      jsPDF: { unit: 'mm', format: 'a4', orientation: 'portrait' }
    };
    html2pdf().set(opt).from(element).save();
  }

  function imprimirNativo() {
    window.print();
  }
</script>

<svelte:head>
  <link rel="preconnect" href="https://fonts.googleapis.com">
  <link href="https://fonts.googleapis.com/css2?family=Inter:wght@300;400;500;600;700&display=swap" rel="stylesheet">
</svelte:head>

<div class="layout-wrapper">
  
  <div class="toolbar no-print">
    <div class="tb-left">
      <button class="btn-icon" onclick={volverAtras}>
        <svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><polyline points="15 18 9 12 15 6"/></svg>
        Regresar
      </button>
    </div>
    <div class="tb-center">Vista previa de Factura Electrónica</div>
    <div class="tb-right">
      <button class="btn-ghost" onclick={imprimirNativo} disabled={!order}>Imprimir</button>
      <button class="btn-solid" onclick={generarPDF} disabled={!order}>Descargar PDF</button>
    </div>
  </div>

  <div class="preview-container">
    
    {#if loading}
      <div class="status-msg">Generando vista de impresión...</div>
    {:else if error}
      <div class="status-msg error">{error}</div>
    {:else if order}

      <div id="print-area" class="a4-sheet">
        
        <header class="doc-header">
          <div class="header-left">
            <h1 class="doc-title">FACTURA</h1>
            <p class="doc-number">Nº {String(order.orderId).padStart(6, '0')}</p>
          </div>
          <div class="header-right">
            <div class="brand-logo">NW</div>
            <div class="company-details">
              <strong>NorthWind Sales S.A.</strong><br>
              RUC: 1791234567001<br>
              Av. República del Salvador N35-76<br>
              Quito, Ecuador<br>
              ventas@northwind.ec
            </div>
          </div>
        </header>

        <div class="divider-thick"></div>

        <div class="meta-grid">
          <div class="meta-block">
            <span class="meta-label">Cliente:</span>
            <strong class="meta-value-lg">{order.customerName}</strong>
            <span class="meta-value text-gray">RUC/ID: {order.customerId}</span>
            <span class="meta-value">{order.shipAddress}</span>
            <span class="meta-value">{order.shipCity}, {order.shipCountry}</span>
          </div>
          
          <div class="meta-block align-right">
            <div class="date-row">
              <span class="meta-label">Fecha y Hora:</span>
              <span class="meta-value strong">{formatearFechaHora(order.orderDate)}</span>
            </div>
            <div class="date-row mt-2">
              <span class="meta-label">Estado:</span>
              <span class="meta-value">Cancelado / A la vista</span>
            </div>
            <div class="status-stamp mt-4">
              <div class="stamp-box">PAGADO</div>
            </div>
          </div>
        </div>

        <div class="items-section">
          <table class="items-table">
            <thead>
              <tr>
                <th class="text-left">Descripción del artículo</th>
                <th class="text-center">Cant.</th>
                <th class="text-right">Precio Unit.</th>
                <th class="text-right">Importe</th>
              </tr>
            </thead>
            <tbody>
              {#each order.orderDetails as item}
                <tr>
                  <td>
                    <span class="item-name">{item.productName}</span>
                    <span class="item-ref">REF: {item.productId}</span>
                  </td>
                  <td class="text-center text-gray">{item.quantity}</td>
                  <td class="text-right text-gray">${item.unitPrice.toFixed(2)}</td>
                  <td class="text-right item-total">${item.subtotal.toFixed(2)}</td>
                </tr>
              {/each}
            </tbody>
          </table>
        </div>

        <div class="summary-section">
          <div class="payment-info">
            <span class="meta-label mb-1">Detalles de Pago</span>
            <span class="meta-value">Efectivo / Transferencia</span>
            <span class="meta-value">Comprobante generado exitosamente.</span>
            <span class="meta-label mt-3 mb-1">Observaciones</span>
            <span class="meta-value text-gray">Esta factura es el soporte de su compra en el sistema NorthWind.</span>
          </div>

          <div class="totals-box">
            <div class="tot-row">
              <span class="tot-label">Subtotal</span>
              <span class="tot-value">${sumSubtotal.toFixed(2)}</span>
            </div>
            <div class="tot-row">
              <span class="tot-label">Impuestos ({ivaPercent}%)</span>
              <span class="tot-value">${taxAmount.toFixed(2)}</span>
            </div>
            <div class="tot-divider"></div>
            <div class="tot-row final">
              <span class="tot-label">Total Neto</span>
              <span class="tot-value highlight">${totalPagar.toFixed(2)} USD</span>
            </div>
          </div>
        </div>

        <footer class="doc-footer">
          <p>Gracias por su compra.</p>
          <p>Documento generado digitalmente el {hoy}.</p>
        </footer>

      </div>
    {/if}
  </div>
</div>

<style>
  :root {
    --text-main: #111827;
    --text-muted: #6b7280;
    --text-light: #9ca3af;
    --bg-page: #f3f4f6;
    --border-color: #e5e7eb;
    --accent: #000000;
  }

  * { box-sizing: border-box; }

  .layout-wrapper {
    font-family: 'Inter', sans-serif;
    background-color: var(--bg-page);
    min-height: 100vh;
    display: flex;
    flex-direction: column;
    color: var(--text-main);
  }

  .toolbar {
    background: #ffffff;
    border-bottom: 1px solid var(--border-color);
    padding: 12px 24px;
    display: flex;
    justify-content: space-between;
    align-items: center;
    position: sticky;
    top: 0;
    z-index: 100;
  }
  .tb-center { font-size: 13px; font-weight: 500; color: var(--text-muted); text-transform: uppercase; letter-spacing: 1px;}
  .tb-right { display: flex; gap: 12px; }

  .btn-icon, .btn-ghost, .btn-solid {
    font-family: 'Inter', sans-serif;
    font-size: 13px;
    font-weight: 600;
    border-radius: 6px;
    cursor: pointer;
    transition: all 0.2s ease;
  }
  .btn-icon { background: none; border: none; color: var(--text-muted); display: flex; align-items: center; gap: 6px; padding: 6px; }
  .btn-icon:hover { color: var(--text-main); }
  .btn-ghost { background: none; border: 1px solid var(--border-color); color: var(--text-main); padding: 8px 16px; }
  .btn-ghost:hover { background: #f9fafb; }
  .btn-solid { background: var(--accent); border: 1px solid var(--accent); color: #ffffff; padding: 8px 16px; }
  .btn-solid:hover { background: #374151; }

  .preview-container { flex: 1; display: flex; justify-content: center; padding: 40px 20px; }
  .status-msg { font-size: 15px; color: var(--text-muted); margin-top: 50px; }

  .a4-sheet {
    background: #ffffff;
    width: 210mm;
    min-height: 297mm;
    padding: 60px 50px;
    box-shadow: 0 10px 25px rgba(0,0,0,0.05);
    display: flex;
    flex-direction: column;
  }

  .doc-header { display: flex; justify-content: space-between; align-items: flex-start; }
  .doc-title { font-size: 42px; font-weight: 300; letter-spacing: -1px; color: #ddd; margin: 0 0 5px 0; line-height: 1; }
  .doc-number { font-size: 16px; font-weight: 700; color: var(--text-main); margin: 0; }

  .header-right { text-align: right; }
  .brand-logo { display: inline-block; background: var(--accent); color: #fff; font-size: 20px; font-weight: 800; padding: 6px 14px; margin-bottom: 12px; }
  .company-details { font-size: 12px; line-height: 1.5; color: var(--text-muted); }

  .divider-thick { height: 2px; background: var(--accent); margin: 30px 0; }

  .meta-grid { display: flex; justify-content: space-between; margin-bottom: 40px; }
  .meta-block { display: flex; flex-direction: column; }
  .align-right { align-items: flex-end; }
  
  .meta-label { font-size: 11px; font-weight: 700; text-transform: uppercase; color: var(--text-light); margin-bottom: 5px; }
  .meta-value-lg { font-size: 18px; font-weight: 700; color: var(--text-main); margin-bottom: 3px; }
  .meta-value { font-size: 13px; color: var(--text-main); }
  .text-gray { color: var(--text-muted); }
  .mt-2 { margin-top: 8px; }
  .mt-4 { margin-top: 24px; }
  
  .date-row { display: flex; gap: 10px; align-items: baseline; justify-content: flex-end; }
  .date-row .strong { font-weight: 600; font-size: 13px; }

  .stamp-box { border: 2px solid #16a34a; color: #16a34a; font-size: 14px; font-weight: 800; padding: 5px 15px; border-radius: 4px; transform: rotate(-8deg); letter-spacing: 2px;}

  .items-section { margin-bottom: 40px; }
  .items-table { width: 100%; border-collapse: collapse; }
  .items-table th { font-size: 11px; font-weight: 700; text-transform: uppercase; color: var(--text-light); border-bottom: 1px solid var(--border-color); padding-bottom: 10px; }
  .items-table td { padding: 15px 0; border-bottom: 1px solid #f9fafb; vertical-align: top; }
  .item-name { display: block; font-size: 14px; font-weight: 600; color: var(--text-main); }
  .item-ref { font-size: 11px; color: var(--text-light); }
  .item-total { font-size: 14px; font-weight: 700; color: var(--text-main); }

  .summary-section { display: flex; justify-content: space-between; align-items: flex-start; }
  .payment-info { width: 50%; }
  .totals-box { width: 35%; }
  
  .tot-row { display: flex; justify-content: space-between; padding: 5px 0; font-size: 13px; }
  .tot-label { color: var(--text-muted); }
  .tot-value { font-weight: 600; color: var(--text-main); }
  .tot-divider { height: 1px; background: var(--border-color); margin: 10px 0; }
  .tot-row.final { align-items: center; }
  .tot-row.final .highlight { font-size: 24px; font-weight: 800; color: #16a34a; }

  .doc-footer { margin-top: auto; padding-top: 40px; text-align: center; font-size: 10px; color: var(--text-light); border-top: 1px solid #f3f4f6;}

  /* ── CONFIGURACIÓN DE IMPRESIÓN ── */
  @media print {
    .no-print, .toolbar { display: none !important; }
    
    /* Obligamos a que desaparezcan los menús oscuros del layout */
    :global(.sidebar), :global(.topbar) { display: none !important; }
    
    /* Reseteamos el shell del layout para que no corte la página */
    :global(body), :global(html), :global(.shell), :global(.main), :global(.content) {
      display: block !important;
      width: 100% !important;
      height: auto !important;
      overflow: visible !important;
      padding: 0 !important;
      margin: 0 !important;
      background: white !important;
    }

    .layout-wrapper { background: none !important; }
    .preview-container { padding: 0 !important; display: block !important; }

    .a4-sheet { 
      box-shadow: none !important; 
      width: 100% !important; 
      padding: 15mm !important; 
      margin: 0 !important; 
    }

    @page { margin: 0; size: A4 portrait; }
    * { -webkit-print-color-adjust: exact !important; print-color-adjust: exact !important; }
  }
</style>