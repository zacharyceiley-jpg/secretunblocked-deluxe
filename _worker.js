export default {
  async fetch(request) {
    const incoming = new URL(request.url);
    const destination = new URL("https://zacharyceiley-jpg.github.io/secretunblockeddeluxe/");
    // Keep query parameters so shared game links continue to open the right game.
    destination.search = incoming.search;
    return Response.redirect(destination.toString(), 302);
  }
};
