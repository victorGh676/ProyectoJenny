<!-- ARCHIVO: src/routes/admin/+page.svelte (redirige a /admin/usuarios) -->
<script>
  import { goto } from '$app/navigation';
  import { onMount } from 'svelte';
  onMount(() => goto('/admin/usuarios'));
</script>