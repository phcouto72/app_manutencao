# Sistema de Controle de Manutenção

Sistema web para controle de manutenção de equipamentos e estrutura predial da empresa.

## O que o sistema faz

- **Login seguro** com senha criptografada (bcrypt) e sessão via NextAuth.
- **Perfis de usuário:** ADMIN, GESTOR, TECNICO, VISUALIZADOR, controlando quem pode
  criar/editar/excluir e quem só consulta.
- **Equipamentos:** cadastro com local, categoria, fabricante, modelo, status e criticidade,
  e etiqueta para impressão.
- **Ordens de serviço** de equipamentos e predial, com checklist, anexos, peças usadas e histórico.
- **Estoque de peças**, fornecedores e pedidos de compra.
- **Planos preventivos e agendamentos**, com aviso automático por e-mail.
- **Relatórios** com impressão em PDF e indicadores (MTBF, MTTR, custos).
- **Configurações:** dados e logo da empresa, categorias, locais, usuários e log de auditoria.

## Como rodar localmente (para testar)

Pré-requisitos: Node.js 20+, PostgreSQL instalado (local ou Docker).

```bash
npm install
cp .env.example .env    # edite com os dados do seu banco local
npx prisma migrate dev --name init
npm run prisma:seed
npm run dev
```

Acesse `http://localhost:3000` — você será redirecionado para a tela de login.
Use o e-mail e senha que apareceram no terminal após o `prisma:seed`.

## Como colocar no ar no TrueNAS SCALE (rede local)

Veja o arquivo **TRUENAS-DEPLOY.md**: guia passo a passo para rodar o sistema como App no
TrueNAS SCALE 25.04, com banco PostgreSQL, anexos em datasets do pool e verificação diária
das preventivas. Os arquivos usados ficam na pasta `truenas/`.

(Os arquivos `EASYPANEL-DEPLOY.md` e `DEPLOY.md` ficam como referência da instalação antiga
em VPS.)

## Estrutura de pastas

```
src/app/login              → tela de login
src/app/(app)/dashboard     → painel principal (protegido por login)
src/app/(app)/equipamentos  → cadastro de equipamentos (protegido por login)
src/app/api                 → rotas de API (autenticação e equipamentos)
src/lib                     → conexão com banco, autenticação, permissões
prisma/schema.prisma         → modelo de dados completo do sistema
```
