# scripts
Amaç: kurulumdan sonra elle çalıştırılan Windows yardımcı betikleri.

## İçerik
- `dogrula.bat` — araçların ve MCP kayıtlarının kurulu olduğunu kontrol eder, hiçbir şeyi değiştirmez
- `graphify-proje.bat` — bir proje klasöründe graphify'i etkinleştirir ve grafiği MCP olarak bağlar
- `mcp-ekstra.bat` — isteğe bağlı MCP sunucuları (context7, sequential-thinking, github)

## Kurallar
- ASCII + CRLF; `claude`, `npm`, `npx` her zaman `call` ile çağrılır.
- MCP kaydı önce `claude mcp remove`, sonra `claude mcp add -s user ... -- cmd /c npx ...`.
