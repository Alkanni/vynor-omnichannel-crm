/* global axios */

import ApiClient from './ApiClient';

class BookingsAPI extends ApiClient {
  constructor() {
    super('bookings', { accountScoped: true });
  }

  // status (one or several), review (unchecked or needs_check), from and to (ISO 8601 times, to left out), contact_id,
  // q (text searched in the notes, details, and contact's phone number), sort (see Booking::SORTS), and page.
  list(params, { signal } = {}) {
    return axios.get(this.url, { params, signal });
  }

  // Marks a booking checked at version, the one the user saw, which books it.
  review(id, version) {
    return axios.post(`${this.url}/${id}/review`, { version });
  }

  // The fields the AI agent of a conversation's inbox asks for; conversationId is the conversation's display id.
  fields(conversationId) {
    return axios.get(`${this.url}/fields`, {
      params: { conversation_id: conversationId },
    });
  }

  // Who recorded and changed a booking, oldest first.
  history(id) {
    return axios.get(`${this.url}/${id}/history`);
  }
}

export default new BookingsAPI();
