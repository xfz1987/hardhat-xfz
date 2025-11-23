import { buildModule } from '@nomicfoundation/hardhat-ignition/modules';

export default buildModule('EventTestModule', (m) => {
	const events = m.contract('EventTest');

	return { events };
});
