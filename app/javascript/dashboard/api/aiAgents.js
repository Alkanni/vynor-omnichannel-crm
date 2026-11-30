/* global axios */
import ApiClient from './ApiClient';

class AiAgentsAPI extends ApiClient {
  constructor() {
    super('ai_agents', { accountScoped: true });
  }

  getModels() {
    return axios.get(`${this.url}/models`);
  }

  duplicate(id) {
    return axios.post(`${this.url}/${id}/duplicate`);
  }

  train(id) {
    return axios.post(`${this.url}/${id}/train`);
  }

  playground(id, messages) {
    return axios.post(`${this.url}/${id}/playground`, { messages });
  }

  updateInboxStatus(id, inboxId, status) {
    return axios.patch(`${this.url}/${id}/inboxes/${inboxId}`, { status });
  }
}

export default new AiAgentsAPI();
