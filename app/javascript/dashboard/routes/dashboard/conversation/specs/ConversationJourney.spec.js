import { mount } from '@vue/test-utils';
import ConversationJourney from '../ConversationJourney.vue';

const mountJourney = conversation =>
  mount(ConversationJourney, { props: { conversation } });

describe('ConversationJourney.vue', () => {
  it('starts the handling time on the first human reply when there is no assignment', () => {
    const wrapper = mountJourney({
      status: 'resolved',
      created_at: 1000,
      journey_bot_started_at: 1000,
      journey_started_at: 2000,
      journey_opened_at: null,
      journey_first_human_reply_at: 2300,
      journey_closed_at: 2600,
    });

    expect(wrapper.text().match(/16:40/g)).toHaveLength(1);
    expect(wrapper.text().match(/05:00/g)).toHaveLength(3);
    wrapper.unmount();
  });

  it('uses the assignment as the service start when it happens before the first reply', () => {
    const wrapper = mountJourney({
      status: 'resolved',
      created_at: 1000,
      journey_bot_started_at: 1000,
      journey_started_at: 2000,
      journey_opened_at: 2150,
      journey_first_human_reply_at: 2300,
      journey_closed_at: 2600,
    });

    expect(wrapper.text()).toContain('02:30');
    expect(wrapper.text().match(/05:00/g)).toHaveLength(1);
    expect(wrapper.text()).toContain('07:30');
    wrapper.unmount();
  });
});
