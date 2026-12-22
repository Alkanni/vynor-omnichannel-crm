/* global axios */
import ApiClient from './ApiClient';

class AiAgentKnowledgeAPI extends ApiClient {
  constructor() {
    super('ai_agents', { accountScoped: true });
  }

  sourcesUrl(agentId) {
    return `${this.url}/${agentId}/knowledge_sources`;
  }

  productsUrl(agentId) {
    return `${this.url}/${agentId}/products`;
  }

  productOptionsUrl(agentId) {
    return `${this.url}/${agentId}/product_options`;
  }

  promotionsUrl(agentId) {
    return `${this.url}/${agentId}/promotions`;
  }

  // The sources of sourceType, all of them, or a page of them with page; query matches the title or the content.
  getSources(agentId, sourceType, { query, page, signal } = {}) {
    return axios.get(this.sourcesUrl(agentId), {
      params: { source_type: sourceType, q: query, page },
      signal,
    });
  }

  createSource(agentId, data) {
    return axios.post(this.sourcesUrl(agentId), data);
  }

  updateSource(agentId, id, data) {
    return axios.patch(`${this.sourcesUrl(agentId)}/${id}`, data);
  }

  deleteSource(agentId, id) {
    return axios.delete(`${this.sourcesUrl(agentId)}/${id}`);
  }

  getStats(agentId, { signal } = {}) {
    return axios.get(`${this.sourcesUrl(agentId)}/stats`, { signal });
  }

  collectLinks(agentId, url) {
    return axios.post(`${this.sourcesUrl(agentId)}/collect_links`, { url });
  }

  addWebsites(agentId, urls) {
    return axios.post(`${this.sourcesUrl(agentId)}/websites`, { urls });
  }

  resyncSource(agentId, id) {
    return axios.post(`${this.sourcesUrl(agentId)}/${id}/resync`);
  }

  getSourceChunks(agentId, id, { signal } = {}) {
    return axios.get(`${this.sourcesUrl(agentId)}/${id}/chunks`, { signal });
  }

  // webQuery is optional; without it the web is not searched.
  testRetrieval(agentId, { query, history, webQuery }, { signal } = {}) {
    return axios.post(
      `${this.url}/${agentId}/retrieval_test`,
      { query, history, web_query: webQuery },
      { signal }
    );
  }

  bulkDeleteSources(agentId, ids) {
    return axios.post(`${this.sourcesUrl(agentId)}/bulk_destroy`, { ids });
  }

  uploadFile(agentId, file, onUploadProgress) {
    const formData = new FormData();
    formData.append('source_type', 'file');
    formData.append('file', file);
    return axios.post(this.sourcesUrl(agentId), formData, { onUploadProgress });
  }

  // A page of the simple and variable products of status (active, the default, or archived) with page, else all of them,
  // each variable product with the variants listed with it; query matches the name or the SKU of a product or of one of
  // those variants, and categoryId keeps those of a category, or those without one ('none'). A page also counts the
  // products of each category the list has without that filter (meta.category_counts).
  getProducts(agentId, { query, page, status, categoryId, signal } = {}) {
    return axios.get(this.productsUrl(agentId), {
      params: { q: query, page, status, category_id: categoryId },
      signal,
    });
  }

  createProduct(agentId, formData) {
    return axios.post(this.productsUrl(agentId), formData);
  }

  createProductVariant(agentId, productId, formData) {
    return axios.post(
      `${this.productsUrl(agentId)}/${productId}/variants`,
      formData
    );
  }

  updateProduct(agentId, id, formData) {
    return axios.patch(`${this.productsUrl(agentId)}/${id}`, formData);
  }

  archiveProduct(agentId, id) {
    return axios.post(`${this.productsUrl(agentId)}/${id}/archive`);
  }

  restoreProduct(agentId, id) {
    return axios.post(`${this.productsUrl(agentId)}/${id}/restore`);
  }

  // Makes the simple product a variable one whose first variant, of variantName and sku (generated when blank), takes
  // its price, price type, price unit, stock, and bonus; the response is the product with that variant.
  convertProduct(agentId, id, { variantName, sku }) {
    return axios.post(`${this.productsUrl(agentId)}/${id}/convert`, {
      variant_name: variantName,
      sku,
    });
  }

  // Moves the variant to the variable product parentId; the response is the variant.
  moveProductVariant(agentId, id, parentId) {
    return axios.post(`${this.productsUrl(agentId)}/${id}/move`, {
      parent_id: parentId,
    });
  }

  // Archives each product of ids it can; the response lists those archived and, with the reason, those it could not.
  bulkArchiveProducts(agentId, ids) {
    return axios.post(`${this.productsUrl(agentId)}/bulk_archive`, { ids });
  }

  // Sets the category of each simple and variable product of ids to categoryId, or none with 'none'; the response lists
  // those changed and, with the reason, those it could not change (a variant has the category of its variable product).
  bulkUpdateProductCategory(agentId, ids, categoryId) {
    return axios.post(`${this.productsUrl(agentId)}/bulk_update_category`, {
      ids,
      category_id: categoryId,
    });
  }

  // The changes of the product and, of a variable product, of its variants, oldest first.
  getProductHistory(agentId, id, { signal } = {}) {
    return axios.get(`${this.productsUrl(agentId)}/${id}/history`, {
      signal,
    });
  }

  // The brands, categories, and price units of the products, of every kind.
  getProductOptions(agentId, { signal } = {}) {
    return axios.get(this.productOptionsUrl(agentId), { signal });
  }

  createProductOption(agentId, { kind, name }) {
    return axios.post(this.productOptionsUrl(agentId), { kind, name });
  }

  updateProductOption(agentId, id, name) {
    return axios.patch(`${this.productOptionsUrl(agentId)}/${id}`, { name });
  }

  deleteProductOption(agentId, id) {
    return axios.delete(`${this.productOptionsUrl(agentId)}/${id}`);
  }

  productImportsUrl(agentId) {
    return `${this.url}/${agentId}/product_imports`;
  }

  // The template of a product import file, as format (xlsx or csv).
  getProductImportTemplate(agentId, format) {
    return axios.get(`${this.productsUrl(agentId)}/template.${format}`, {
      responseType: 'blob',
    });
  }

  // Smart Export of the active products as an import file of format (xlsx or csv): mode all, selected (the products of
  // ids, of any type; a variant brings its variable product), or filtered (every product query and categoryId find, on
  // all pages).
  exportProducts(agentId, { format, mode, ids, query, categoryId }) {
    return axios.get(`${this.productsUrl(agentId)}/export.${format}`, {
      params: { mode, ids, q: query, category_id: categoryId },
      responseType: 'blob',
    });
  }

  // Previews file without changing any product; the response is the import with its rows and groups.
  previewProductImport(agentId, file) {
    const formData = new FormData();
    formData.append('file', file);
    return axios.post(this.productImportsUrl(agentId), formData);
  }

  getProductImport(agentId, id, { signal } = {}) {
    return axios.get(`${this.productImportsUrl(agentId)}/${id}`, { signal });
  }

  confirmProductImport(agentId, id) {
    return axios.post(`${this.productImportsUrl(agentId)}/${id}/confirm`);
  }

  cancelProductImport(agentId, id) {
    return axios.delete(`${this.productImportsUrl(agentId)}/${id}`);
  }

  // A page of the confirmed imports, newest first, without their rows.
  getProductImports(agentId, { page, signal } = {}) {
    return axios.get(this.productImportsUrl(agentId), {
      params: { page },
      signal,
    });
  }

  // status is active, scheduled, or archived; blank returns every promotion.
  getPromotions(agentId, { query, status, signal } = {}) {
    return axios.get(this.promotionsUrl(agentId), {
      params: { q: query, status },
      signal,
    });
  }

  createPromotion(agentId, data) {
    return axios.post(this.promotionsUrl(agentId), data);
  }

  updatePromotion(agentId, id, data) {
    return axios.patch(`${this.promotionsUrl(agentId)}/${id}`, data);
  }

  deletePromotion(agentId, id) {
    return axios.delete(`${this.promotionsUrl(agentId)}/${id}`);
  }

  bulkDeletePromotions(agentId, ids) {
    return axios.post(`${this.promotionsUrl(agentId)}/bulk_destroy`, { ids });
  }
}

export default new AiAgentKnowledgeAPI();
