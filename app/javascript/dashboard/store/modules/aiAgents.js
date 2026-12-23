import AiAgentsAPI from 'dashboard/api/aiAgents';
import { throwErrorMessage } from 'dashboard/store/utils/api';
import { createStore } from '../storeFactory';

export default createStore({
  name: 'AiAgent',
  API: AiAgentsAPI,
  actions: mutationTypes => ({
    // Unlike the shared show action, this keeps the axios error so the detail page can tell a missing agent (404)
    // from a failed load.
    async show({ commit }, id) {
      commit(mutationTypes.SET_UI_FLAG, { fetchingItem: true });
      try {
        const response = await AiAgentsAPI.show(id);
        commit(mutationTypes.UPSERT, response.data);
        return response.data;
      } finally {
        commit(mutationTypes.SET_UI_FLAG, { fetchingItem: false });
      }
    },
    async duplicate({ commit }, id) {
      commit(mutationTypes.SET_UI_FLAG, { creatingItem: true });
      try {
        const response = await AiAgentsAPI.duplicate(id);
        commit(mutationTypes.UPSERT, response.data);
        return response.data;
      } catch (error) {
        return throwErrorMessage(error);
      } finally {
        commit(mutationTypes.SET_UI_FLAG, { creatingItem: false });
      }
    },
  }),
});
