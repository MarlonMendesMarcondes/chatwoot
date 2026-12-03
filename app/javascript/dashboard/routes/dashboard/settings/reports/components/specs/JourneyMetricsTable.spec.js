import { mount } from '@vue/test-utils';
import JourneyMetricsTable from '../overview/JourneyMetricsTable.vue';

const mountTable = (props = {}) =>
  mount(JourneyMetricsTable, {
    props: {
      rows: [{ name: 'Team A', waiting: 2, longest_wait: 90 }],
      nameHeader: 'Team',
      metricKeys: ['waiting', 'longest_wait'],
      emptyMessage: 'No queue data',
      ...props,
    },
  });

describe('JourneyMetricsTable.vue', () => {
  it('renders counts and formatted durations', () => {
    const wrapper = mountTable();

    expect(wrapper.text()).toContain('Team A');
    expect(wrapper.text()).toContain('2');
    expect(wrapper.text()).toContain('01:30');
  });

  it('shows the empty state when there are no rows', () => {
    const wrapper = mountTable({ rows: [] });

    expect(wrapper.text()).toContain('No queue data');
  });

  it('does not show the empty state while loading', () => {
    const wrapper = mountTable({ rows: [], isLoading: true });

    expect(wrapper.text()).not.toContain('No queue data');
    expect(wrapper.find('table').exists()).toBe(false);
  });
});
