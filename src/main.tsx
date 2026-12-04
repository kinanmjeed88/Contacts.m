import { StrictMode } from 'react';
import { createRoot } from 'react-dom/client';
import './fonts/browserFonts';
import './styles/global.css';
import App from './App';

const container = document.getElementById('root');
if (!container) throw new Error('عنصر الجذر #root غير موجود في index.html');

createRoot(container).render(
  <StrictMode>
    <App />
  </StrictMode>,
);
