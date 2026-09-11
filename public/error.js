(function () {
  var home = document.getElementById("home");
  var back = document.getElementById("back");
  var heading = document.querySelector(
    document.documentElement.lang === "pt-BR" ? "h1 .copy-pt" : "h1 .copy-en"
  );

  if (home) home.setAttribute("href", "/");
  if (heading) document.title = heading.textContent.trim();
  if (!back) return;

  back.addEventListener("click", function (event) {
    var referrer = document.referrer;
    if (!referrer) return;

    try {
      if (new URL(referrer).origin !== location.origin) return;
    } catch (_) {
      return;
    }

    event.preventDefault();
    history.back();
  });
})();
