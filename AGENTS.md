# Instruções do projeto

## Commits

Ao terminar uma mudança e conferir os testes, faça o commit e o push na `main` deste repositório. Não deixe trabalho pronto só na pasta local.

- Faça commits pequenos, um por assunto. Antes de cada um, confira `git status` e `git diff --cached --stat`.
- O GitHub recusa arquivos acima de 100 MB e pushes acima de 2 GB. Mantenha cada arquivo abaixo de 50 MB. Se precisar versionar áudios ou imagens, divida em commits de cerca de 10 MB e faça o push de cada lote.
- Mantenha fora do Git o que o `.gitignore` já exclui, como `.build/`, `dist/`, credenciais e outros arquivos gerados.
- Este repositório é público. Antes do commit, confira se não há dados pessoais, endereços privados nem chaves.
