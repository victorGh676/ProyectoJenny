<!-- ARCHIVO: src/routes/+page.svelte (redirige a /login) -->
<script>
  import { goto } from '$app/navigation';
  import { onMount } from 'svelte';
 
  onMount(() => {
    goto('/login');
  });
</script>
 