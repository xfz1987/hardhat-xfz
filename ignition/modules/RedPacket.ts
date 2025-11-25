import { buildModule } from '@nomicfoundation/hardhat-ignition/modules';

export default buildModule('RedPacketModule', (m) => {
	const events = m.contract('RedPacket', [
		'0x853932B2Fb0eD2D9DCc77c4dB6665a3A8504F7cF',
	]);

	return { events };
});
