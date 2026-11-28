// Measure rendered elements in CSS pixels. Both pages use the same browser session.
(() => {
  const reference = Boolean(document.querySelector('#product-form'));
  const selectors = {
    form: ['#product-form', '.products-e-editor'],
    photo: ['.product-photo-stage', '.products-e-photo-stage'],
    identity: ['#section-identity', '#product-identity'],
    heading: ['#section-identity .panel-header', '#product-identity .catalog-card-heading'],
    title: ['#section-identity .panel-header h2', '#product-identity .catalog-card-heading h2'],
    body: ['#section-identity .panel-body', '#product-identity .catalog-card-body'],
    name: ['#name', '#product_name'],
    code: ['#code', '#product_code'],
    sku: ['#sku', '#product_sku'],
    barcode: ['#barcode', '#product_barcode'],
    description: ['#description', '#product_description'],
    price: ['#price', '#product_price'],
    pricing: ['#section-pricing', '#product-pricing'],
    classification: ['#section-classification', '#product-classification'],
    variants: ['#section-variants', '#product-variants'],
    presentations: ['#section-presentations', '#product-presentations'],
    barcodes: ['#section-barcodes', '#product-barcodes']
  };
  const metrics = {};
  for (const [key, pair] of Object.entries(selectors)) {
    const element = document.querySelector(pair[reference ? 0 : 1]);
    if (!element) continue;
    const bounds = element.getBoundingClientRect();
    const css = getComputedStyle(element);
    metrics[key] = {
      x: bounds.x, y: bounds.y + scrollY, w: bounds.width, h: bounds.height,
      padding: css.padding, color: css.color, background: css.backgroundColor,
      radius: css.borderRadius, border: css.border, shadow: css.boxShadow,
      font: css.fontFamily, size: css.fontSize, weight: css.fontWeight
    };
  }
  return {viewport: [innerWidth, innerHeight], client: document.documentElement.clientWidth,
    overflow: document.documentElement.scrollWidth > innerWidth, elements: metrics};
})()
