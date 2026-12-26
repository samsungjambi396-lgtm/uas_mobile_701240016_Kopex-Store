import { app } from './app.js';
import { PORT } from './config.js';

app.listen(PORT, '0.0.0.0', () => {
  console.log(`KOPEX STORE API siap di http://localhost:${PORT}/api/v1`);
  console.log(`Untuk emulator Flutter: http://10.0.2.2:${PORT}/api/v1`);
});
