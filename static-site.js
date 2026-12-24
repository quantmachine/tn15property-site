/* Replaces what Drupal did on the server: catalogue filters, sorting and forms. */
(function () {
  'use strict';
  var grid = document.querySelector('#tn15-property-grid');
  var cards = grid ? Array.prototype.slice.call(grid.querySelectorAll('[data-order]')) : [];

  if (cards.length) {
    var params = new URLSearchParams(location.search);
    var get = function (key) { return (params.get(key) || '').trim(); };
    var budgets = {
      under_25: [0, 2500000], '25_to_50': [2500000, 5000000],
      '50_to_100': [5000000, 10000000], above_100: [10000000, Infinity]
    };
    var q = get('q').toLowerCase();
    var budget = budgets[get('budget')];
    var shown = cards.filter(function (c) {
      var d = c.dataset, price = Number(d.price);
      var ok = (!get('category') || d.category === get('category')) &&
        (!get('district') || d.district === get('district')) &&
        (get('availability') !== 'sold' || d.sold === '1') &&
        (get('availability') !== 'open' || d.sold === '0') &&
        (!budget || (d.price !== '' && (price > budget[0] || budget[0] === 0) && price <= budget[1])) &&
        (!q || d.text.indexOf(q) !== -1);
      c.hidden = !ok;
      c.style.display = ok ? '' : 'none';
      return ok;
    });

    var newest = function (a, b) { return b.dataset.created - a.dataset.created || a.dataset.order - b.dataset.order; };
    var sorts = {
      price_asc: function (a, b) { return a.dataset.price - b.dataset.price || newest(a, b); },
      price_desc: function (a, b) { return b.dataset.price - a.dataset.price || newest(a, b); },
      newest: newest
    };
    if (sorts[get('sort')]) {
      shown.sort(sorts[get('sort')]).forEach(function (c) { grid.appendChild(c); });
    }

    var count = document.querySelector('.tn15-results-count span');
    if (count) { count.textContent = shown.length; }

    ['category', 'district', 'budget', 'availability', 'q', 'sort'].forEach(function (key) {
      if (!get(key)) { return; }
      document.querySelectorAll('form [name="' + key + '"]').forEach(function (el) { el.value = get(key); });
      var sort = document.querySelector('#sort-select-cat');
      if (sort && key !== 'sort') {
        var hidden = document.createElement('input');
        hidden.type = 'hidden'; hidden.name = key; hidden.value = get(key);
        sort.form.appendChild(hidden);
      }
    });

    var home = location.pathname;
    if (['category', 'district', 'budget', 'availability', 'q'].some(get)) {
      var actions = document.querySelector('.tn15-filter-actions');
      if (actions) {
        var clear = document.createElement('a');
        clear.href = home; clear.className = 'tn15-btn-reset-filters'; clear.textContent = '✕ Clear Filters';
        actions.appendChild(clear);
      }
    }
    if (!shown.length) {
      var empty = document.createElement('p');
      empty.style.cssText = 'text-align:center;padding:64px 24px;color:#64748b';
      empty.textContent = 'No matching properties found. Try clearing your filters or selecting a different district.';
      grid.parentNode.insertBefore(empty, grid);
    }
  }

  document.querySelectorAll('form[data-whatsapp-form]').forEach(function (form) {
    form.addEventListener('submit', function (e) {
      e.preventDefault();
      var lines = ['*' + form.dataset.whatsappForm + '*'];
      Array.prototype.forEach.call(form.elements, function (el) {
        if (!el.name || !el.value || /^(hidden|submit|checkbox|file|password)$/.test(el.type)) { return; }
        var label = form.querySelector('label[for="' + el.id + '"]');
        var name = label ? label.textContent.replace(/\*|\(Optional\)/g, '').trim() : el.name;
        var value = el.tagName === 'SELECT' ? el.options[el.selectedIndex].text : el.value.trim();
        lines.push(name + ': ' + value);
      });
      location.href = form.getAttribute('action') + '?text=' + encodeURIComponent(lines.join('\n'));
    });
  });
})();
