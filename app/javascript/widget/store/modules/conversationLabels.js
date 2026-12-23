import conversationLabels from '../../api/conversationLabels';
import { sendMessage } from 'widget/helpers/utils';
import { parseErrorData } from 'widget/store/modules/contacts';
import {
  SET_LABEL_ERROR,
  REMOVE_LABEL_ERROR,
} from '../../constants/errorTypes';

const state = {};

export const getters = {};

export const actions = {
  create: async ({ commit, rootGetters }, label) => {
    if (!rootGetters['conversationAttributes/getConversationParams']?.id) {
      commit('conversation/setPendingLabels', label, { root: true });
      return;
    }
    try {
      await conversationLabels.create(label);
    } catch (error) {
      const data = parseErrorData(error);
      sendMessage({ event: 'error', errorType: SET_LABEL_ERROR, data });
    }
  },
  destroy: async ({ commit, rootGetters }, label) => {
    if (!rootGetters['conversationAttributes/getConversationParams']?.id) {
      commit('conversation/removePendingLabel', label, { root: true });
      return;
    }
    try {
      await conversationLabels.destroy(label);
    } catch (error) {
      const data = parseErrorData(error);
      sendMessage({ event: 'error', errorType: REMOVE_LABEL_ERROR, data });
    }
  },
};

export const mutations = {};

export default {
  namespaced: true,
  state,
  getters,
  actions,
  mutations,
};
