import aiAgents from '../../aiAgents';
import AiAgentsAPI from 'dashboard/api/aiAgents';

vi.mock('dashboard/api/aiAgents', () => ({ default: { show: vi.fn() } }));

const commit = vi.fn();

describe('aiAgents store #show', () => {
  beforeEach(() => {
    commit.mockClear();
  });

  it('stores the loaded agent', async () => {
    AiAgentsAPI.show.mockResolvedValue({ data: { id: 5, name: 'CS' } });

    const agent = await aiAgents.actions.show({ commit }, 5);

    expect(agent).toEqual({ id: 5, name: 'CS' });
    expect(commit.mock.calls).toEqual([
      ['SET_AIAGENT_UI_FLAG', { fetchingItem: true }],
      ['UPSERT_AIAGENT', { id: 5, name: 'CS' }],
      ['SET_AIAGENT_UI_FLAG', { fetchingItem: false }],
    ]);
  });

  it('rethrows the API error with its status so a 404 can be told apart', async () => {
    const notFound = { response: { status: 404 } };
    AiAgentsAPI.show.mockRejectedValue(notFound);

    await expect(aiAgents.actions.show({ commit }, 5)).rejects.toBe(notFound);
    expect(commit.mock.calls).toEqual([
      ['SET_AIAGENT_UI_FLAG', { fetchingItem: true }],
      ['SET_AIAGENT_UI_FLAG', { fetchingItem: false }],
    ]);
  });
});
