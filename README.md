# SAT Cashback — Flutter

Frontend Flutter (Web, Android e iOS) do SAT Cashback. Substitui o frontend React `zapcashback/` e consome o backend existente `api-zapcashback/` sem alterações. O React continua no repositório como referência e plano de recuperação.

O app não acessa o Firebird, o PostgreSQL nem a Evolution API e não guarda credenciais desses serviços. Ele só recebe a URL da API SAT e a chave anônima pública do Supabase, a mesma que o React já expõe no navegador.

## Stack

Flutter 3.24.3 / Dart 3.5.3, Material 3, Riverpod 2 (sem geração de código), GoRouter 15, Dio 5, fl_chart 0.69, flutter_secure_storage.

> `fl_chart` está fixado em `<0.70`: as versões 0.70 e posteriores exigem Flutter 3.27 ou mais novo. Ao atualizar o Flutter, a restrição pode ser removida.

## Estrutura

```
lib/
  core/        config (Env), network (SatApi, interceptors, erros), format, theme, router, widgets, download
  features/
    auth/      login, sessão Supabase (GoTrue via Dio), armazenamento seguro, renovação de token
    access/    escopo do usuário (GET /sat/access): função, filiais, gravação no ERP
    dashboard/ indicadores, gráficos e insights
    clients/   listagem, resumo, exportação, perfil, itens da venda, consentimento
    cashback/  extrato, lançamento, resgate, operações, regras das lojas
    marketing/ público SAT, campanhas, histórico de mensagens, automações
    settings/  conta, permissões e integrações
```

Cada feature tem `data/` (repositório + providers) e `presentation/` (telas). Regras financeiras, como cálculo de crédito, saldos, resgate e validade, ficam no backend. O app só exibe os valores e devolve, na confirmação, o valor que a API simulou.

## Inventário da migração

| Rota | Tela React | Flutter | Endpoints |
| --- | --- | --- | --- |
| `/login` | LoginPage | ✅ "Lembrar de mim" agora funciona | Supabase `/auth/v1/token` |
| `/dashboard` | SatDashboard | ✅ períodos rápidos, datas, filial, 8 indicadores, 4 gráficos, resumo, insights, cashback do período | `/dashboard`, `/dashboard/cashback` |
| `/contacts` | SatClients | ✅ busca, cidade, ordenação, paginação, resumo, exportação CSV/XLSX | `/clients`, `/clients/summary`, `/clients/export.*` |
| `/contacts/:id` | SatClient | ✅ perfil, métricas, compras, itens da venda, carteira, créditos a vencer, mensagens, consentimento (admin da rede) | `/clients/:id`, `/clients/:id/cashback`, `/clients/:id/sales/:date/:sale/items`, `PUT /clients/:id/consent` |
| `/cashback` | SatCashback | ✅ extrato com filtros, lançamento (simular → confirmar), resgate com confirmação, operações pelo sistema | `/cashback`, `/cashback/preview`, `POST /cashback`, `/cashback/redemptions`, `/cashback/operations` |
| `/cashback/rules` | SatRules | ✅ somente leitura (admin) | `/rules` |
| `/sat-audience` | SatAudience | ✅ 12 filtros, contagem, campanha com agendamento e prévia, campanhas, histórico | `/audiences/preview`, `/campaigns`, `/campaigns/:id/messages` |
| `/sat-audience/automations` | SatAutomations | ✅ 6 eventos, dias, mensagem, ativação (admin da rede) | `/automations`, `PUT /automations/:event` |
| `/settings` | SettingsPage (dados fixos, sem backend) | ✅ conta, função, filiais, gravação no ERP, atalhos, status das integrações | `/access` |
| `/segmentation`, `/campaigns`, `/history`, `/automations` | redirecionamentos | ✅ mesmos redirecionamentos | — |

O React tinha ainda `ContactsPage`, `AutomationsPage`, `Index` e `SettingsPage copy`: arquivos de demonstração com dados fixos e sem rota. Eles não foram migrados.

### Diferenças intencionais

- **Gasto mínimo e ticket médio mínimo** (Público SAT) são digitados em reais e convertidos para centavos antes do envio. O contrato da API continua o mesmo.
- **Configurações**: o React mostrava campos fictícios da Evolution API, incluindo uma chave de exemplo. O Flutter mostra só dados reais e deixa claro que as integrações são configuradas no backend.
- **Login**: os números de marketing do painel lateral (98%, 45%, 3x) foram retirados porque não vinham de dados reais. O link "Esqueceu a senha?", que não fazia nada no React, também saiu.

### Pendências

Nenhuma delas tem endpoint no backend:

- Recuperação de senha, que depende de um fluxo de redirect no Supabase.
- Edição de dados da empresa, filiais, usuários e permissões. Hoje as permissões ficam em `app_metadata.sat` no Supabase.
- Configuração da Evolution API e do ERP pela interface (hoje são variáveis de ambiente do backend).
- Estorno de cashback pelo sistema. Já era uma pendência do backend (veja `SAT-CASHBACK.md`).
- Status de entrega via webhook da Evolution.

## Autenticação e segurança

- O login usa o Supabase Auth com usuário ou e-mail. Usuários sem `@` recebem o sufixo `@app.local`, como no React.
- O access token vai como `Authorization: Bearer` para a API SAT. Ele é renovado 60 s antes de expirar, e só uma renovação roda por vez. Se a API responder 401, o app tenta renovar uma vez e repete a requisição. Se não der, encerra a sessão e mostra "Sua sessão expirou".
- **Armazenamento da sessão**: no Android e no iOS, Keystore/Keychain via `flutter_secure_storage`. Na Web, `localStorage` cifrado com WebCrypto, com a chave guardada no próprio navegador. A proteção é equivalente à do `supabase-js` no React e depende de HTTPS e de ausência de XSS. Sem "Lembrar de mim", a sessão fica só na memória.
- As rotas são protegidas pelo GoRouter, que leva a `/splash` e depois `/login?from=...`, voltando ao destino após o login. Os botões e telas aparecem conforme a função (`admin`, `operator`, `reader`) e as filiais. O backend continua sendo a autoridade final.

## Configuração

Copie `env/example.json` para `env/dev.json` e preencha os valores. Os arquivos `env/*.json` não são versionados.

```json
{
  "SUPABASE_URL": "https://SEU-PROJETO.supabase.co",
  "SUPABASE_ANON_KEY": "chave-anon-publica",
  "SAT_API_URL": "http://127.0.0.1:3333"
}
```

`SAT_API_URL` é a raiz da API, sem `/sat`. O backend já libera CORS (`cors()`), então o app chama a API diretamente, sem proxy.

## Execução local

```bash
# backend (outro terminal)
cd ../api-zapcashback && npm install && npm run dev

# frontend Flutter
flutter pub get
flutter run -d chrome --dart-define-from-file=env/dev.json
```

## Qualidade

```bash
flutter analyze
flutter test        # unitários, widgets e layout de todas as telas em 1440×900 e 390×844
flutter build web --release --dart-define-from-file=env/dev.json
```

## Publicação no Railway

1. Crie um serviço apontando para esta pasta (Root Directory `sat_cashback_flutter`). O `railway.json` seleciona o `Dockerfile`.
2. Defina as variáveis do serviço `SUPABASE_URL`, `SUPABASE_ANON_KEY` e `SAT_API_URL` (URL pública da API). O Railway as repassa como build args, e o build falha se alguma estiver faltando.
3. O Dockerfile compila com `ghcr.io/cirruslabs/flutter:3.24.3` e serve o resultado com nginx na porta `$PORT`. Rotas como `/contacts/123` caem no `index.html`, e `main.dart.js` e `index.html` não ficam em cache.
4. Gere um domínio para o serviço e valide login, dashboard, clientes, cashback e marketing com usuários reais.
5. Depois da validação, aponte o domínio de produção para este serviço. Mantenha o serviço React disponível até concluir o período de observação.

Variáveis são embutidas no build: ao mudar a URL da API, faça um novo deploy.

## Android e iOS

As pastas `android/` e `ios/` foram geradas, e o código não depende de recursos exclusivos da Web: o download usa import condicional e grava na pasta de documentos do app. **Os builds móveis ainda não foram testados.** Antes de publicar, rode `flutter build apk` / `flutter build ipa`, confira o `minSdkVersion` exigido pelo `flutter_secure_storage` e use uma `SAT_API_URL` acessível pelo aparelho (não `127.0.0.1`).
