import bookings from '../bookings';
import ApiClient from '../ApiClient';

describe('#BookingsAPI', () => {
  it('creates correct instance', () => {
    expect(bookings).toBeInstanceOf(ApiClient);
    expect(bookings).toHaveProperty('list');
    expect(bookings).toHaveProperty('update');
    expect(bookings.url).toBe('/api/v1/bookings');
  });

  describe('API calls', () => {
    const originalAxios = window.axios;
    const axiosMock = {
      get: vi.fn(() => Promise.resolve()),
      patch: vi.fn(() => Promise.resolve()),
      post: vi.fn(() => Promise.resolve()),
    };

    beforeEach(() => {
      window.axios = axiosMock;
      Object.defineProperty(bookings, 'accountIdFromRoute', {
        get: () => '1',
        configurable: true,
      });
    });

    afterEach(() => {
      window.axios = originalAxios;
      delete bookings.accountIdFromRoute;
    });

    it('#list sends the filters as query parameters', () => {
      const params = {
        status: 'confirmed',
        from: '2026-11-20T00:00:00.000Z',
        page: 2,
      };

      bookings.list(params);

      expect(axiosMock.get).toHaveBeenCalledWith(
        '/api/v1/accounts/1/bookings',
        { params }
      );
    });

    it('#list passes the signal that cancels the request', () => {
      const { signal } = new AbortController();

      bookings.list({ page: 1 }, { signal });

      expect(axiosMock.get).toHaveBeenCalledWith(
        '/api/v1/accounts/1/bookings',
        { params: { page: 1 }, signal }
      );
    });

    it('#update sends the cancellation of a booking with its version', () => {
      const cancellation = {
        status: 'cancelled',
        cancel_reason: 'Pelanggan sakit',
        version: 2,
      };

      bookings.update(7, cancellation);

      expect(axiosMock.patch).toHaveBeenCalledWith(
        '/api/v1/accounts/1/bookings/7',
        cancellation
      );
    });

    it('#review checks a booking at the version the user saw', () => {
      bookings.review(7, 2);

      expect(axiosMock.post).toHaveBeenCalledWith(
        '/api/v1/accounts/1/bookings/7/review',
        { version: 2 }
      );
    });

    it('#fields asks for the booking fields of a conversation', () => {
      bookings.fields(12);

      expect(axiosMock.get).toHaveBeenCalledWith(
        '/api/v1/accounts/1/bookings/fields',
        { params: { conversation_id: 12 } }
      );
    });

    it('#history asks for the history of a booking', () => {
      bookings.history(7);

      expect(axiosMock.get).toHaveBeenCalledWith(
        '/api/v1/accounts/1/bookings/7/history'
      );
    });
  });
});
