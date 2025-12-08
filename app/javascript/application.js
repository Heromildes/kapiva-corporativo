// Configure your import map in config/importmap.rb. Read more: https://github.com/rails/importmap-rails
import "@hotwired/turbo-rails"
import "controllers"
import "app"


document.addEventListener("turbo:load", () => {
    if (window.Alpine) {
      window.Alpine.flushAndStopDeferringMutations();
      window.Alpine.init();
    }
  });
// ActionText removido - não é mais usado no finance

