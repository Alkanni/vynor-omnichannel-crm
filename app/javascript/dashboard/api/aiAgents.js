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

  // takeover: which open conversations turning the agent on takes over (none, unassigned, or all).
  updateInboxStatus(id, inboxId, status, takeover) {
    return axios.patch(`${this.url}/${id}/inboxes/${inboxId}`, {
      status,
      takeover,
    });
  }

  getOpenConversations(id, inboxId) {
    return axios.get(`${this.url}/${id}/inboxes/${inboxId}/open_conversations`);
  }
}

export default new AiAgentsAPI();
