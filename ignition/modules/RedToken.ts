import { buildModule } from '@nomicfoundation/hardhat-ignition/modules';

export default buildModule('RedTokenModule', (m) => {
	const events = m.contract('RedToken');

	return { events };
});
