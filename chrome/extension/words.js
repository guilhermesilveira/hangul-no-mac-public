'use strict';
// Portuguese forms | English forms | Korean. A trailing + includes the plural in -s.
// The first Portuguese form is a stable key. Keep it when adding inflections.
const HANGUL_WORDS = `
# Casa e vida cotidiana
casa+ lar lares|house+ home+|집
família+|family families|가족
quarto+|room+ bedroom+|방
sala+|lounge+|거실
cozinha+|kitchen+|부엌
banheiro+|bathroom+ restroom+|화장실
jardim jardins|garden+|정원
quintal quintais|backyard+|마당
varanda+|balcony balconies|발코니
apartamento+|apartment+|아파트
prédio+ edifício+|building+|건물
andar andares|storey storeys|층
escada+|stairs staircase+|계단
elevador elevadores|elevator+|엘리베이터
telhado+|roof+|지붕
teto+|ceiling+|천장
chão|floor+|바닥
parede+|wall+|벽
janela+|window+|창문
porta+|door+|문
entrada+|entrance+|입구
saída+|exit+|출구
chave+|key+|열쇠
mesa+|table+|탁자
cadeira+|chair+|의자
sofá+|sofa+ couch couches|소파
cama+|bed+|침대
travesseiro+|pillow+|베개
cobertor cobertores|blanket+|담요
armário+|wardrobe+ closet+|옷장
gaveta+|drawer+|서랍
espelho+|mirror+|거울
lâmpada+|lamp+|전등
relógio+|clock+ watch watches|시계
tapete+|carpet+ rug+|카펫
cortina+|curtain+|커튼
lixo|trash garbage|쓰레기
sacola+|bag+|가방
geladeira+|refrigerator+ fridge+|냉장고
fogão fogões|stove+|가스레인지
forno+|oven+|오븐
pia+|sink+|싱크대
torneira+|faucet+|수도꼭지
chuveiro+|shower+|샤워기
toalha+|towel+|수건
sabão sabonete+|soap|비누
escova+|brush brushes|솔
limpeza+|cleaning|청소
roupa+|clothes clothing|옷
camisa+|shirt+|셔츠
camiseta+|tee+|티셔츠
calça+|pants trousers|바지
vestido+|dress dresses|원피스
saia+|skirt+|치마
casaco+|coat+ jacket+|외투
meia+|sock+|양말
sapato+|shoe+|신발
bota+|boot+|부츠
chapéu+|hat+|모자
luva+|glove+|장갑
óculos|glasses|안경
bolsa+|handbag+ purse+|핸드백
mochila+|backpack+|배낭
carteira+|wallet+|지갑
anel anéis|ring+|반지
presente+|gift+|선물
embalagem embalagens|packaging|포장
caixa+|box boxes|상자
brinquedo+|toy+|장난감
boneca+|doll+|인형
objeto+|object+|물건
coisa+|thing+|것
# Pessoas e convivência
pessoa+|person people|사람
gente|folks|사람들
homem homens|man men|남자
mulher mulheres|woman women|여자
criança+|child children kid+|아이
bebê+|baby babies|아기
menino+ garoto+|boy+|소년
menina+ garota+|girl+|소녀
adulto+ adulta+|adult+|어른
jovem jovens|youth+|청년
adolescente+|teenager+|청소년
idoso+ idosa+|elder+|노인
mãe+ mamãe+|mother+ mom+ mum+|엄마
pai papai+|father+ dad+|아빠
pais|parents|부모님
filho+|son+|아들
filha+|daughter+|딸
irmão irmãos|brother+|형제
irmã irmãs|sister+|자매
avô+ vovô+|grandfather+ grandpa+|할아버지
avó vovó+|grandmother+ grandma+|할머니
avós|grandparents|조부모님
neto+|grandson+|손자
neta+|granddaughter+|손녀
primo+ prima+|cousin+|사촌
marido+ esposo+|husband+|남편
esposa+|wife wives|아내
casal casais|couple+|커플
amigo+ amiga+|friend+|친구
amizade+|friendship+|우정
vizinho+ vizinha+|neighbor+ neighbour+|이웃
colega+|colleague+|동료
convidado+ convidada+|guest+|손님
cliente+|customer+ client+|고객
professor professores professora+|teacher+|선생님
aluno+ aluna+ estudante+|student+|학생
médico+ médica+|doctor+ physician+|의사
enfermeiro+ enfermeira+|nurse+|간호사
escritor escritores escritora+|writer+|작가
autor autores autora+|author+|저자
artista+|artist+|예술가
cientista+|scientist+|과학자
pesquisador pesquisadores pesquisadora+|researcher+|연구자
engenheiro+ engenheira+|engineer+|엔지니어
motorista+|driver+|운전사
jornalista+|journalist+|기자
ator atores|actor+|배우
atriz atrizes|actress actresses|여배우
cantor cantores cantora+|singer+|가수
líder líderes|leader+|지도자
chefe+|boss bosses|상사
diretor diretores diretora+|director+|감독
membro+|member+|회원
funcionário+ funcionária+|employee+|직원
trabalhador trabalhadores trabalhadora+|worker+|노동자
turista+|tourist+|관광객
passageiro+ passageira+|passenger+|승객
população populações|population+|인구
cidadão cidadãos cidadã cidadãs|citizen+|시민
comunidade+|community communities|공동체
sociedade+|society societies|사회
público|audience+|관객
multidão multidões|crowd+|군중
nome+|name+|이름
idade+|age+|나이
aniversário+|birthday+|생일
casamento+|wedding+ marriage+|결혼
nascimento+|birth+|탄생
vida+|life lives|삶
morte+|death+|죽음
# Tempo e calendário
dia+|day+|날
manhã manhãs|morning+|아침
tarde+|afternoon+|오후
noite+|night+ evening+|밤
madrugada+|dawn+|새벽
hoje|today|오늘
ontem|yesterday|어제
amanhã|tomorrow|내일
agora|now|지금
depois|afterwards later|나중에
antes|before|전에
cedo|early|일찍
sempre|always|항상
nunca|never|절대
geralmente|usually|보통
ainda|still|아직
talvez|maybe perhaps|아마
também|also|또한
apenas somente|only|오직
novamente|again|다시
juntos juntas|together|함께
primeiro+ primeira+|first|첫 번째
último+ última+|last|마지막
próximo+ próxima+|next|다음
anterior anteriores|previous|이전
momento+|moment+|순간
hora+|hour+|시간
minuto+|minute+|분
segundo segundos|second+|초
instante+|instant+|순간
semana+|week+|주
mês meses|month+|달
ano+|year+|년
década+|decade+|십 년
século+|century centuries|세기
data+|date+|날짜
calendário+|calendar+|달력
horário+|schedule+|일정
prazo+|deadline+|기한
feriado+|holiday+|공휴일
férias|vacation+|휴가
passado|past|과거
futuro+|future+|미래
época+|era+|시대
período+|period+|기간
tempo+|time+|시간
vez vezes||번
domingo+|sunday+|일요일
sábado+|saturday+|토요일
janeiro|january|일월
fevereiro|february|이월
março|march|삼월
abril|april|사월
maio|may|오월
junho|june|유월
julho|july|칠월
agosto|august|팔월
setembro|september|구월
outubro|october|시월
novembro|november|십일월
dezembro|december|십이월
primavera+|spring|봄
verão verões|summer+|여름
outono+|autumn+|가을
inverno+|winter+|겨울
# Alimentação
água+|water|물
comida+ alimento+|food+|음식
bebida+|beverage+ drink+|음료
refeição refeições|meal+|식사
almoço+|lunch lunches|점심
jantar jantares|dinner+|저녁
lanche+|snack+|간식
sobremesa+|dessert+|디저트
café+|coffee+|커피
cafeteria+|cafe+ café+|카페
chá+|tea+|차
leite|milk|우유
suco+|juice+|주스
cerveja+|beer+|맥주
vinho+|wine+|와인
pão pães|bread|빵
arroz|rice|밥
feijão feijões|bean+|콩
massa+ macarrão|pasta noodles|면
sopa+|soup+|수프
salada+|salad+|샐러드
carne+|meat+|고기
frango+|chicken+|닭고기
peixe+|fish|생선
ovo+|egg+|달걀
queijo+|cheese+|치즈
manteiga|butter|버터
óleo+ azeite+|oil+|기름
molho+|sauce+|소스
açúcar|sugar|설탕
sal|salt|소금
pimenta+|pepper+|후추
cebola+|onion+|양파
alho|garlic|마늘
batata+|potato potatoes|감자
cenoura+|carrot+|당근
tomate+|tomato tomatoes|토마토
milho|corn|옥수수
vegetal vegetais legume+ verdura+|vegetable+|채소
fruta+|fruit+|과일
maçã maçãs|apple+|사과
banana+|banana+|바나나
laranja+|orange+|오렌지
uva+|grape+|포도
morango+|strawberry strawberries|딸기
melancia+|watermelon+|수박
limão limões|lemon+|레몬
abacaxi+|pineapple+|파인애플
coco+|coconut+|코코넛
bolo+|cake+|케이크
chocolate+|chocolate+|초콜릿
biscoito+|cookie+ biscuit+|쿠키
sorvete+||아이스크림
doce+|candy candies|사탕
mel|honey|꿀
sanduíche+|sandwich sandwiches|샌드위치
pizza+|pizza+|피자
sabor sabores|flavor+ flavour+ taste+|맛
cheiro+|smell+|냄새
fome|hunger|배고픔
sede|thirst|갈증
prato+|plate+ dish dishes|접시
copo+|cup+|컵
xícara+|teacup+|찻잔
garrafa+|bottle+|병
colher colheres|spoon+|숟가락
garfo+|fork+|포크
ingrediente+|ingredient+|재료
cardápio+|menu+|메뉴
receita+|recipe+|조리법
restaurante+|restaurant+|식당
padaria+|bakery bakeries|빵집
# Natureza
mundo+|world+|세계
planeta+|planet+|행성
terra+|earth land|땅
sol|sun|태양
lua+|moon+|달
estrela+|star+|별
espaço+|space+|공간
universo+|universe+|우주
céu+|sky skies|하늘
nuvem nuvens|cloud+|구름
ar|air|공기
vento+|wind+|바람
chuva+|rain|비
neve|snow|눈
gelo|ice|얼음
tempestade+|storm+|폭풍
trovão trovões|thunder|천둥
raio+|lightning|번개
neblina+|fog|안개
clima+|weather climate+|날씨
temperatura+|temperature+|온도
frio|cold|추위
calor|heat|더위
umidade|humidity|습도
luz luzes|light+|빛
sombra+|shadow+ shade|그림자
fogo+|fire+|불
fumaça|smoke|연기
natureza|nature|자연
paisagem paisagens|landscape+ scenery|풍경
mar mares|sea+|바다
oceano+|ocean+|대양
praia+|beach beaches|해변
areia+|sand|모래
onda+|wave+|파도
ilha+|island+|섬
costa|coast+|해안
rio+|river+|강
lago+|lake+|호수
lagoa+|pond+|연못
cachoeira+|waterfall+|폭포
montanha+|mountain+|산
colina+|hill+|언덕
vale+|valley+|계곡
pedra+|stone+ rock+|돌
solo+|soil+|토양
campo+|field+ countryside|들판
fazenda+|farm+|농장
floresta+ bosque+|forest+ woods|숲
árvore+|tree+|나무
folha+|leaf leaves|잎
raiz raízes|root+|뿌리
semente+|seed+|씨앗
planta+|plant+|식물
flor flores|flower+|꽃
rosa+|rose+|장미
grama|grass|잔디
madeira+|wood|목재
metal metais|metal+|금속
ouro|gold|금
prata|silver|은
ferro|iron|철
vidro+|glass|유리
plástico+|plastic+|플라스틱
material materiais|material+|재료
animal animais|animal+|동물
cachorro+ cão cães|dog+|개
gato+ gata+|cat+|고양이
pássaro+ ave+|bird+|새
cavalo+|horse+|말
vaca+|cow+|소
porco+|pig+|돼지
ovelha+|sheep|양
coelho+|rabbit+|토끼
rato+|mouse mice rat+|쥐
urso+|bear+|곰
leão leões|lion+|사자
tigre+|tiger+|호랑이
elefante+|elephant+|코끼리
macaco+|monkey+|원숭이
baleia+|whale+|고래
golfinho+|dolphin+|돌고래
tartaruga+|turtle+|거북이
cobra+|snake+|뱀
inseto+|insect+|곤충
abelha+|bee+|벌
borboleta+|butterfly butterflies|나비
espécie+|species|종
# Lugares e deslocamento
país países|country countries|나라
continente+|continent+|대륙
região regiões|region+|지역
cidade+|city cities|도시
capital capitais|capital+|수도
bairro+|neighborhood+ neighbourhood+|동네
vila+ aldeia+|village+|마을
rua+|street+|거리
estrada+|road+|도로
avenida+|avenue+|대로
calçada+|sidewalk+|인도
ponte+|bridge+|다리
túnel túneis|tunnel+|터널
praça+|square+ plaza+|광장
parque+|park+|공원
centro+|center+ centre+ downtown|중심
torre+|tower+|탑
palácio+|palace+|궁전
templo+|temple+|사원
igreja+|church churches|교회
museu+|museum+|박물관
hotel hotéis|hotel+|호텔
escritório+|office+|사무실
loja+|shop+ store+|가게
livraria+|bookstore+ bookshop+|서점
biblioteca+|library libraries|도서관
mercado+|market+|시장
supermercado+|supermarket+|슈퍼마켓
feira+|fair+|장터
farmácia+|pharmacy pharmacies|약국
hospital hospitais|hospital+|병원
aeroporto+|airport+|공항
porto+|port+ harbor+ harbour+|항구
estação estações|station+|역
carro+ automóvel automóveis|car+ automobile+|자동차
veículo+|vehicle+|차량
ônibus|bus buses|버스
metrô+|subway+ metro+|지하철
trem trens|train+|기차
avião aviões|airplane+ plane+ aircraft|비행기
voo+|flight+|비행
táxi+|taxi+ cab+|택시
bicicleta+|bicycle+ bike+|자전거
moto+ motocicleta+|motorcycle+|오토바이
caminhão caminhões|truck+|트럭
barco+|boat+|배
navio+|ship+|선박
roda+|wheel+|바퀴
trânsito|traffic|교통
transporte+|transport transportation|교통편
viagem viagens|trip+ travel journey+|여행
turismo|tourism|관광
passeio+|tour+|관광
trilha+|trail+|산길
caminhada+|hike+|산책
caminho+|path+ way+|길
rota+|route+|경로
distância+|distance+|거리
mapa+|map+|지도
destino+|destination+|목적지
endereço+|address addresses|주소
local locais lugar lugares|place+ location+|장소
lado+|side+|쪽
direção direções|direction+|방향
esquerda|left|왼쪽
direita|right|오른쪽
frente+|front+|앞
norte|north|북쪽
sul|south|남쪽
leste|east|동쪽
oeste|west|서쪽
aqui|here|여기
ali lá|there|거기
longe|far|멀리
perto|near nearby|가까이
dentro|inside|안
fora|outside|밖
chegada+|arrival+|도착
partida+|departure+|출발
passagem passagens bilhete+ ingresso+|ticket+|표
mala+ bagagem bagagens|luggage baggage|짐
passaporte+|passport+|여권
reserva+|reservation+ booking+|예약
brasil|brazil|브라질
coreia coréia|korea|한국
japão|japan|일본
china|china|중국
frança|france|프랑스
alemanha|germany|독일
portugal|portugal|포르투갈
argentina|argentina|아르헨티나
espanha|spain|스페인
itália|italy|이탈리아
seul|seoul|서울
tóquio|tokyo|도쿄
europa|europe|유럽
ásia|asia|아시아
áfrica|africa|아프리카
américa|america|아메리카
# Línguas, cultura e educação
livro+|book+|책
página+|page+|페이지
capítulo+|chapter+|장
título+|title+|제목
texto+|text+|글
trecho+|passage+|구절
parágrafo+|paragraph+|문단
palavra+|word+|단어
frase+|sentence+ phrase+|문장
letra+|letter+|글자
idioma+ língua+|language+|언어
coreano|korean|한국어
inglês|english|영어
português|portuguese|포르투갈어
japonês|japanese|일본어
francês|french|프랑스어
alemão|german|독일어
espanhol|spanish|스페인어
chinês|chinese|중국어
tradução traduções|translation+|번역
dicionário+|dictionary dictionaries|사전
vocabulário+|vocabulary|어휘
gramática+|grammar|문법
significado+|meaning+|의미
exemplo+|example+|예시
pronúncia+|pronunciation|발음
leitura+|reading|독서
escrita+|writing|글쓰기
aprendizado aprendizagem|learning|학습
conhecimento+|knowledge|지식
estudo+|study studies|공부
ensino|teaching|교육
educação|education|교육
escola+|school+|학교
universidade+ faculdade+|university universities college+|대학교
classe+ turma+|class classes|학급
aula+ lição lições|lesson+|수업
curso+|course+|과정
treino+ treinamento+|training|훈련
exercício+|exercise+|운동
tarefa+|task+ homework|과제
prova+ exame+|exam+|시험
teste+|test+|검사
nota+|grade+|점수
pergunta+ questão questões|question+|질문
resposta+|answer+ reply replies|답변
dúvida+|doubt+|의문
caderno+|notebook+|공책
caneta+|pen+|펜
lápis|pencil+|연필
papel papéis|paper+|종이
papelaria+|stationery|문구
carta+||편지
história+|story stories history|이야기
conto+|tale+|이야기
romance+|novel+|소설
poema+|poem+|시
poesia+|poetry|시
literatura|literature|문학
cultura+|culture+|문화
tradição tradições|tradition+|전통
arte+|art+|예술
pintura+|painting+|그림
desenho+|drawing+|그림
imagem imagens|image+|이미지
foto+ fotografia+|photo+ photograph+ picture+|사진
câmera+|camera+|카메라
filme+|film+ movie+|영화
cinema+|cinema+|영화관
teatro+|theater+ theatre+|극장
série+|series|시리즈
cena+|scene+|장면
personagem personagens|character+|등장인물
vídeo+|video+|동영상
episódio+|episode+|회
canal canais|channel+|채널
música+|music|음악
canção canções|song+|노래
som sons|sound+|소리
voz vozes|voice+|목소리
barulho+|noise+|소음
silêncio|silence|침묵
piano+|piano+|피아노
violão violões guitarra+|guitar+|기타
dança+|dance+|춤
festa+|party parties|파티
festival festivais|festival+|축제
evento+|event+|행사
espetáculo+|concert+|공연
esporte+|sport+|스포츠
jogo+|game+|게임
jogador jogadores jogadora+|player+|선수
equipe+ time times|team+|팀
futebol|football soccer|축구
basquete|basketball|농구
bola+|ball+|공
gol gols|goal+|골
estádio+|stadium+|경기장
campeonato+|championship+|선수권 대회
vitória+|victory victories|승리
derrota+|defeat+|패배
prêmio+|prize+ award+|상
competição competições|competition+|경쟁
corrida+|race+|경주
piscina+|pool+|수영장
# Conhecimento e tecnologia
notícia+|news|뉴스
informação informações|information|정보
jornal jornais|newspaper+|신문
revista+|magazine+|잡지
artigo+|article+|기사
relatório+|report+|보고서
entrevista+|interview+|인터뷰
pesquisa+|research survey+|연구
ciência+|science+|과학
tecnologia+|technology technologies|기술
matemática|math maths mathematics|수학
física|physics|물리학
química|chemistry|화학
biologia|biology|생물학
engenharia|engineering|공학
energia+|energy|에너지
eletricidade|electricity|전기
motor motores|engine+ motor+|엔진
máquina+|machine+|기계
ferramenta+|tool+|도구
instrumento+|instrument+|기구
equipamento+|equipment|장비
produto+|product+|제품
modelo+|model+|모델
tipo+|type+ kind+|유형
recurso+|resource+|자원
método+|method+|방법
técnica+|technique+|기법
teoria+|theory theories|이론
experimento+|experiment+|실험
experiência+|experience+|경험
descoberta+|discovery discoveries|발견
invenção invenções|invention+|발명
projeto+|project+|프로젝트
evidência+|evidence|증거
fenômeno+|phenomenon phenomena|현상
causa+|cause+|원인
efeito+|effect+|효과
resultado+|result+|결과
número+|number+|숫자
quantidade+|quantity quantities amount+|양
medida+|measurement+|측정
peso+|weight+|무게
tamanho+|size+|크기
velocidade+|speed+|속도
altura+|height+|높이
largura+|width+|너비
comprimento+|length+|길이
volume+|volume+|부피
metade+|half halves|절반
parte+|part+|부분
ponto+|point+|점
linha+|line+|선
círculo+|circle+|원
forma+|shape+ form+|형태
figura+|figure+|도형
ângulo+|angle+|각도
zero|zero|영
milhão milhões|million+|백만
bilhão bilhões|billion+|십억
porcentagem porcentagens percentual percentuais|percent percentage+|백분율
computador computadores|computer+|컴퓨터
notebook+|laptop+|노트북
telefone+ celular celulares|phone+ cellphone+|전화기
smartphone+|smartphone+|스마트폰
tela+ ecrã ecrãs|screen+ display+|화면
teclado+|keyboard+|키보드
monitor monitores|monitor+|모니터
bateria+|battery batteries|배터리
cabo+|cable+|케이블
dispositivo+|device+|기기
impressora+|printer+|프린터
computação|computing|컴퓨팅
software+|software|소프트웨어
programa+|program+ programme+|프로그램
programação|programming|프로그래밍
aplicativo+ app+|app+ application+|앱
sistema+|system+|시스템
usuário+ usuária+|user+|사용자
pasta+|folder+|폴더
arquivo+|file+|파일
documento+|document+|문서
código+|code+|코드
senha+|password+|비밀번호
perfil perfis|profile+|프로필
internet|internet|인터넷
site+|website+ site+|웹사이트
navegador navegadores|browser+|브라우저
aba+|tab+|탭
link+|link+|링크
rede+|network+|네트워크
conexão conexões|connection+|연결
acesso+|access|접근
contato+|contact+|연락처
mensagem mensagens|message+|메시지
email+|email+|이메일
conversa+|conversation+ chat+|대화
chamada+|call+|통화
comentário+|comment+|댓글
postagem postagens|post+|게시물
publicação publicações|publication+|출판물
lista+|list+|목록
opção opções|option+|선택지
botão botões|button+|버튼
ícone+|icon+|아이콘
atualização atualizações|update+|업데이트
versão versões|version+|버전
instalação instalações|installation+|설치
configuração configurações ajuste+|settings configuration+|설정
erro+|error+ mistake+|오류
falha+|failure+|실패
solução soluções|solution+|해결책
problema+|problem+ issue+|문제
função funções|function+|기능
processo+|process processes|과정
estrutura+|structure+|구조
serviço+|service+|서비스
dados|data|데이터
memória+|memory memories|기억
inteligência+|intelligence|지능
artificial artificiais|artificial|인공
robô+|robot+|로봇
assistente+|assistant+|비서
filtro+|filter+|필터
painel painéis|panel+|패널
padrão padrões|pattern+|패턴
formato+|format+|형식
fórum fóruns|forum+|포럼
plataforma+|platform+|플랫폼
conteúdo+|content|내용
segurança|security safety|안전
privacidade|privacy|개인정보 보호
proteção proteções|protection|보호
# Trabalho, economia e notícias
trabalho+|work job+|일
emprego+|employment|일자리
profissão profissões|profession+|직업
carreira+|career+|경력
empresa+|company companies|회사
negócio+|business businesses|사업
organização organizações|organization+ organisation+|조직
marca+|brand+|브랜드
fábrica+|factory factories|공장
indústria+|industry industries|산업
economia+|economy economies|경제
comércio|commerce trade|무역
banco+|bank+|은행
dinheiro|money cash|돈
moeda+|coin+ currency currencies|화폐
dólar dólares|dollar+|달러
valor valores|value+|가치
preço+|price+|가격
custo+|cost+|비용
lucro+|profit+|이익
salário+|salary salaries wage+|월급
renda+|income|소득
pagamento+|payment+|결제
imposto+|tax taxes|세금
taxa+|fee+ rate+|요금
juros||이자
compra+|purchase+|구매
venda+|sale+|판매
desconto+|discount+|할인
contrato+|contract+|계약
orçamento+|budget+|예산
dívida+|debt+|부채
investimento+|investment+|투자
investidor investidores investidora+|investor+|투자자
cartão cartões|card+|카드
conta+|account+|계좌
fatura+|invoice+|청구서
pedido+|order+|주문
envio+|shipment+ dispatch dispatches|발송
pacote+ encomenda+|package+ parcel+|소포
entrega+|delivery deliveries|배송
submissão submissões|submission+|제출
formulário+||양식
ajuda+||도움
espera+||대기
oferta+|offer+|제안
estoque+|inventory|재고
produção produções|production|생산
consumo+|consumption|소비
consumidor consumidores consumidora+|consumer+|소비자
despesa+ gasto+|expense+|지출
finanças|finances|재정
reunião reuniões|meeting+|회의
acordo+|agreement+|합의
plano+|plan+|계획
planejamento+|planning|계획
estratégia+|strategy strategies|전략
objetivo+ meta+|objective+ target+|목표
oportunidade+|opportunity opportunities|기회
sucesso+|success successes|성공
risco+|risk+|위험
competência+ habilidade+|skill+|기술
relação relações|relationship+ relation+|관계
responsabilidade+|responsibility responsibilities|책임
atividade+|activity activities|활동
decisão decisões|decision+|결정
escolha+|choice+|선택
mudança+|change+|변화
crescimento+|growth|성장
redução reduções|reduction+|감소
queda+|decline+|하락
desenvolvimento+|development+|발전
aumento+|increase+|증가
demanda+|demand+|수요
qualidade+|quality qualities|품질
governo+|government+|정부
estado+|state+|상태
política+|politics policy policies|정치
presidente+|president+|대통령
ministro+ ministra+|minister+|장관
eleição eleições|election+|선거
voto+|vote+|투표
lei leis|law+|법
regra+|rule+|규칙
justiça|justice|정의
tribunal tribunais|court+|법원
polícia|police|경찰
liberdade+|freedom+|자유
democracia+|democracy democracies|민주주의
poder poderes|power+|힘
paz|peace|평화
guerra+|war+|전쟁
conflito+|conflict+|갈등
crise+|crisis crises|위기
apoio+|support|지원
opinião opiniões|opinion+|의견
debate+|debate+|토론
discussão discussões|discussion+|논의
impacto+|impact+|영향
influência+|influence+|영향
comunicação comunicações|communication+|소통
grupo+|group+|그룹
assunto+ tema+|subject+ topic+|주제
fonte+|source+|출처
fato+|fact+|사실
resumo+|summary summaries|요약
caso+|case+|사례
situação situações|situation+|상황
realidade+|reality realities|현실
verdade+|truth+|진실
mentira+|lie+|거짓말
segredo+|secret+|비밀
motivo+ razão razões|reason+|이유
sucessão sucessões|succession+|계승
proposta+|proposal+|제안
notificação notificações|notification+|알림
# Corpo e saúde
corpo+|body bodies|몸
cabeça+|head+|머리
rosto+|face+|얼굴
olho+|eye+|눈
nariz narizes|nose+|코
boca+|mouth+|입
dente+|tooth teeth|이
lábio+|lip+|입술
orelha+|ear+|귀
cabelo+|hair|머리카락
pescoço+|neck+|목
garganta+|throat+|목구멍
ombro+|shoulder+|어깨
braço+|arm+|팔
mão+|hand+|손
dedo+|finger+|손가락
unha+|fingernail+|손톱
peito+|chest+|가슴
coração corações|heart+|심장
pulmão pulmões|lung+|폐
estômago+|stomach+|위
barriga+|belly bellies|배
fígado+|liver+|간
costas||등
cintura+|waist+|허리
perna+|leg+|다리
joelho+|knee+|무릎
pé pés|foot feet|발
pele+|skin|피부
osso+|bone+|뼈
músculo+|muscle+|근육
sangue|blood|피
cérebro+|brain+|뇌
saúde|health|건강
doença+|illness illnesses disease+|질병
dor dores|pain+|통증
febre+|fever+|열
tosse+|cough+|기침
gripe|flu|독감
resfriado+||감기
vírus|virus viruses|바이러스
bactéria+|bacterium bacteria|세균
vacina+|vaccine+|백신
remédio+ medicamento+|medication+|약
tratamento+|treatment+|치료
paciente+|patient+|환자
cirurgia+|surgery surgeries|수술
clínica+|clinic+|진료소
sono|sleep|잠
descanso+|rest|휴식
respiração|breathing|호흡
alimentação nutrição|nutrition|영양
cansaço|fatigue|피로
ferida+|wound+|상처
gravidez|pregnancy|임신
sintoma+|symptom+|증상
emergência+|emergency emergencies|응급 상황
# Emoções, ideias e convivência
sentimento+|feeling+|감정
emoção emoções|emotion+|감정
amor amores|love|사랑
alegria+|joy+|기쁨
felicidade+|happiness|행복
tristeza+|sadness|슬픔
medo+|fear+|두려움
raiva|anger|분노
surpresa+|surprise+|놀라움
esperança+|hope+|희망
sonho+|dream+|꿈
sorriso+|smile+|미소
riso+ risada+|laughter|웃음
lágrima+|tear+|눈물
coragem|courage|용기
confiança|trust|신뢰
respeito+|respect|존중
paciência|patience|인내
orgulho|pride|자부심
solidão|loneliness|외로움
ansiedade|anxiety|불안
preocupação preocupações|worry worries|걱정
estresse stress|stress|스트레스
interesse+|interest+|관심
desejo+|wish wishes desire+|소망
vontade+|willpower|의지
prazer prazeres|pleasure+|즐거움
carinho|affection|애정
sorte|luck|행운
abraço+|hug+|포옹
beijo+|kiss kisses|키스
desculpa+|apology apologies|사과
convite+|invitation+|초대
visita+|visit+|방문
promessa+|promise+|약속
atenção|attention|주의
imaginação|imagination|상상력
ideia+|idea+|생각
pensamento+|thought+|생각
mente+|mind+|마음
alma+|soul+|영혼
lembrança+|recollection+|추억
beleza+|beauty|아름다움
humor|humor humour|유머
meditação|meditation|명상
hábito+|habit+|습관
rotina+|routine+|일상
personalidade+|personality personalities|성격
curiosidade+|curiosity|호기심
criatividade|creativity|창의력
talento+|talent+|재능
capacidade+|ability abilities|능력
dificuldade+|difficulty difficulties|어려움
desafio+|challenge+|도전
esforço+|effort+|노력
necessidade+|need+|필요
vantagem vantagens|advantage+|장점
desvantagem desvantagens|disadvantage+|단점
diferença+|difference+|차이
semelhança+|similarity similarities|유사점
preferência+|preference+|선호
# Cores e descrições
cor cores|color+ colour+|색
azul azuis|blue|파란색
vermelho+ vermelha+|red|빨간색
verde+|green|초록색
amarelo+ amarela+|yellow|노란색
branco+ branca+|white|흰색
preto+ preta+|black|검은색
cinza+|gray grey|회색
marrom marrons|brown|갈색
roxo+ roxa+|purple|보라색
colorido+ colorida+|colorful colourful|다채롭다
grande+|big large|크다
pequeno+ pequena+|small little|작다
novo+ nova+|new|새롭다
velho+ velha+|old|오래되다
antigo+ antiga+|ancient|오래되다
moderno+ moderna+|modern|현대적이다
bom bons boa+|good|좋다
ruim ruins|bad|나쁘다
melhor melhores|better|더 좋다
pior piores|worse|더 나쁘다
bonito+ bonita+ lindo+ linda+ belo+ bela+|beautiful pretty|아름답다
feio+ feia+|ugly|못생기다
feliz felizes|happy|행복하다
triste+|sad|슬프다
alegre+|cheerful|기쁘다
interessante+|interesting|흥미롭다
famoso+ famosa+|famous|유명하다
importante+|important|중요하다
necessário+ necessária+|necessary|필요하다
possível possíveis|possible|가능하다
impossível impossíveis|impossible|불가능하다
difícil difíceis|difficult|어렵다
fácil fáceis|easy|쉽다
simples|simple|간단하다
complexo+ complexa+|complex|복잡하다
rápido+ rápida+|quick fast|빠르다
lento+ lenta+|slow|느리다
forte+|strong|강하다
fraco+ fraca+|weak|약하다
alto+ alta+|high tall|높다
baixo+ baixa+|low|낮다
longo+ longa+ comprido+ comprida+|long|길다
curto+ curta+|short|짧다
largo+ larga+|wide|넓다
estreito+ estreita+|narrow|좁다
profundo+ profunda+|deep|깊다
pesado+ pesada+|heavy|무겁다
caro+|expensive|비싸다
barato+ barata+|cheap|싸다
quente+|hot|뜨겁다
morno+ morna+|warm|따뜻하다
fresco+ fresca+|fresh|신선하다
delicioso+ deliciosa+ gostoso+ gostosa+|delicious tasty|맛있다
salgado+ salgada+|salty|짜다
amargo+ amarga+|bitter|쓰다
picante+|spicy|맵다
limpo+ limpa+|clean|깨끗하다
sujo+ suja+|dirty|더럽다
escuro+ escura+|dark|어둡다
brilhante+|bright shiny|빛나다
vazio+ vazia+|empty|비어 있다
cheio+ cheia+|full|가득하다
aberto+ aberta+|open|열려 있다
fechado+ fechada+|closed|닫혀 있다
quieto+ quieta+ silencioso+ silenciosa+|quiet|조용하다
ocupado+ ocupada+|busy|바쁘다
cansado+ cansada+|tired|피곤하다
saudável saudáveis|healthy|건강하다
perigoso+ perigosa+|dangerous|위험하다
confortável confortáveis|comfortable|편안하다
gentil gentis|kindhearted|친절하다
inteligente+|smart clever|똑똑하다
especial especiais|special|특별하다
estranho+ estranha+|strange|이상하다
diferente+|different|다르다
igual iguais|equal|같다
semelhante+|similar|비슷하다
útil úteis|useful|유용하다
perfeito+ perfeita+|perfect|완벽하다
suficiente+|enough|충분하다
pronto+ pronta+|ready|준비되다
gratuito+ gratuita+ grátis||무료
# Saudações e expressões
olá oi|hello hi|안녕하세요
tchau adeus|goodbye bye|안녕
obrigado obrigada|thanks|감사합니다
parabéns|congratulations|축하합니다
sim|yes|네
realmente|really|정말
rapidamente|quickly|빨리
lentamente devagar|slowly|천천히
raramente|rarely|드물게
frequentemente|often frequently|자주
exatamente|exactly|정확히
finalmente|finally|드디어
imediatamente|immediately|즉시
recentemente|recently|최근에
especialmente principalmente|especially|특히
quase|almost nearly|거의
totalmente completamente|completely entirely|완전히
provavelmente|probably|아마
diretamente|directly|직접
facilmente|easily|쉽게
certamente|certainly|분명히
gratuitamente||무료로
sozinho+ sozinha+|alone|혼자
juntamente||함께
# Ações no cotidiano
aprender aprendo aprende aprendem aprendi aprendeu aprendemos aprendendo|learn learns learned learnt|배우다
ensinar ensina ensinam ensinou ensinando|teach teaches taught|가르치다
estudar estuda estudam estudando estudou|studied studying|공부하다
ler leio lê leem li leu lemos leram lendo|read reads|읽다
escrever escrevo escreve escrevem escreveu escrevendo|write writes wrote written|쓰다
falar falo falam falou falando|speak speaks spoke spoken speaking|말하다
ouvir ouço ouve ouvem ouviu ouvindo|hear hears heard|듣다
escutar escuto escuta escutam escutando|listen listens listened listening|듣다
dizer digo diz dizem disse dizendo|say says said saying|말하다
conversar conversam conversando|chatting|이야기하다
perguntar pergunto perguntou perguntam|ask asks asked asking|묻다
responder respondo responde respondeu respondem|replied replying|대답하다
entender entendo entende entendem entendeu entendi entendendo compreender compreende|understand understands understood|이해하다
saber sei sabemos sabem|know knows knew known|알다
conhecer conheço conhece conhecem conheceu||알다
explicar explico explica explicam explicou explicando|explain explains explained explaining|설명하다
traduzir traduzo traduz traduzem traduziu traduzindo|translate translates translated translating|번역하다
esquecer esqueço esquece esquecem esqueceu|forget forgets forgot forgotten|잊다
lembrar lembro lembra lembram lembrou|remember remembers remembered|기억하다
pensar penso pensa pensam pensou pensando|think thinks thinking|생각하다
imaginar imagino imagina imaginou|imagine imagines imagined|상상하다
acreditar acredito acredita acreditam acreditou|believe believes believed|믿다
tentar tento tenta tentam tentou tentando|try tries tried trying|시도하다
escolher escolho escolhe escolhem escolheu|choose chooses chose chosen|고르다
decidir decido decide decidem decidiu|decide decides decided|결정하다
encontrar encontra encontram encontrou encontrei|find finds found|찾다
procurar procuro procura procuram procurou buscar|search searches searched searching|찾다
descobrir descubro descobre descobriu descobriram|discover discovers discovered|발견하다
ver vejo vê veem vi viu vimos viram|see sees saw seen seeing|보다
olhar olha olham olhou olhando|look looks looked looking|보다
mostrar mostro mostra mostram mostrou mostrando|show shows showed shown|보여 주다
querer quero quer queremos querem|want wants wanted|원하다
gostar gosta gostam gostou||좋아하다
amar amo amam amou|loves loved loving|사랑하다
ajudar ajudo ajudam ajudou ajudando|help helps helped helping|돕다
sorrir sorri sorrindo|smiled smiling|미소 짓다
rir riu rindo|laugh laughs laughed laughing|웃다
chorar chorou chorando|cry cries cried crying|울다
sentir sinto sente sentem sentiu|feel feels felt|느끼다
viver vive vivem viveu vivendo|live lived living|살다
morar moro mora moram morou||살다
nascer nasceu nasceram|born|태어나다
crescer cresce crescem cresceu crescendo|grow grows grew grown|자라다
morrer morreu morreram|die dies died dying|죽다
comer come comem comemos comeu comendo|eat eats ate eaten eating|먹다
beber bebo bebe bebem bebi bebeu bebemos beberam bebendo|drank drinking|마시다
cozinhar cozinho cozinham cozinhou cozinhando|cook cooks cooked cooking|요리하다
preparar prepara preparam preparou preparando|prepare prepares prepared preparing|준비하다
dormir durmo dorme dormem dormiu dormindo|sleeps slept sleeping|자다
acordar acorda acordam acordou acordando|wake wakes woke waking|일어나다
descansar descansou descansando|rested resting|쉬다
trabalhar trabalha trabalham trabalhou trabalhando|works worked working|일하다
brincar brinca brincam brincou brincando||놀다
jogar jogam jogou jogando|play plays played playing|놀다
cantar canta cantam cantou cantando|sing sings sang singing|노래하다
dançar dançam dançou dançando|danced dancing|춤추다
desenhar desenha desenham desenhou|draw draws drew drawn|그리다
nadar nadam nadou nadando|swim swims swam swimming|수영하다
correr corro corre correm correu correndo|run runs ran running|달리다
caminhar caminha caminham caminhou caminhando|walk walks walked walking|걷다
viajar viajo viaja viajam viajou viajando|travels traveled travelled traveling travelling|여행하다
dirigir dirijo dirige dirigem dirigiu dirigindo|drive drives drove driving|운전하다
chegar chego chega chegam chegou chegando chegamos|arrive arrives arrived arriving|도착하다
voltar volto voltam voltou voltando|return returns returned returning|돌아가다
sair saio sai saem saiu saindo|leave leaving|나가다
entrar entro entra entram entrou entrando|enter enters entered entering|들어가다
subir sobe sobem subiu subindo|climb climbs climbed climbing|올라가다
descer desço desce descem desceu descendo|descend descends descended|내려가다
atravessar atravessa atravessou|cross crosses crossed crossing|건너다
sentar sentou sentado+ sentada+|sit sits sat sitting|앉다
esperar espero esperam esperou esperando|wait waits waited waiting|기다리다
visitar visito visitam visitou visitando|visited visiting|방문하다
comprar compro compram comprou comprando|buy buys bought buying|사다
vender vende vendem vendeu vendendo|sell sells sold selling|팔다
pagar pagam pagou pagando|pay pays paid paying|지불하다
pedir peço pede pedem pediu pedindo||요청하다
receber recebo recebe recebem recebeu recebendo|receive receives received receiving|받다
enviar envia enviam enviei enviou enviamos enviaram enviarei enviando|send sends sent sending|보내다
trazer trago traz trazem trouxe trazendo|bring brings brought bringing|가져오다
levar levo leva levam levou levando||가져가다
pegar pego pega pegam pegou pegando|grab grabs grabbed|잡다
guardar guardo guardam guardou||보관하다
colocar coloco coloca colocam colocou colocando|put puts putting|놓다
tirar tiram tirou tirando||빼다
abrir abro abre abrem abriu abrindo|opens opened opening|열다
fechar fecho fecha fecham fechou fechando|close closes closing|닫다
lavar lavo lava lavam lavou lavando|wash washes washed washing|씻다
limpar limpam limpou limpando|cleaned|청소하다
vestir veste vestiu|wear wears wore wearing|입다
fazer faço faz fazem fez fazendo fazemos|doing|하다
começar começa começam começou começando iniciar iniciou|begin begins began begun start starts started starting|시작하다
terminar termino termina terminam terminou terminando|finish finishes finished|끝내다
continuar continua continuam continuou|continue continues continued|계속하다
parar parou pararam|stop stops stopped stopping|멈추다
mudar muda mudam mudou mudando|changed changing|바꾸다
criar crio cria criam criou criando|create creates created creating|만들다
construir constrói construiu construindo|build builds built|짓다
usar usa usam usou usando utilizar utiliza utilizam|use uses used using|사용하다
funcionar funciona funcionam funcionou funcionando||작동하다
tocar tocam tocou tocando|touch touches touched touching|만지다
clicar clique clica clicou clicando|click clicks clicked clicking|클릭하다
salvar salva salvou salvando|save saves saved saving|저장하다
compartilhar compartilha compartilham compartilhou|share shares shared sharing|공유하다
adicionar adiciona adicionam adicionou|add adds added adding|추가하다
excluir exclui excluiu apagar apaga|delete deletes deleted|삭제하다
editar edita editou|edit edits edited editing|편집하다
baixar baixou baixando|download downloads downloaded downloading|다운로드하다
instalar instala instalou instalando|install installs installed installing|설치하다
atualizar atualiza atualizou atualizando|updated updating|업데이트하다
conectar conecta conectou|connect connects connected|연결하다
desenvolver desenvolve desenvolvem desenvolveu desenvolvendo|develop develops developed developing|개발하다
melhorar melhora melhoram melhorou melhorando|improve improves improved improving|개선하다
aumentar aumenta aumentam aumentou aumentando|increased increasing|늘리다
reduzir reduz reduzem reduziu reduzindo|reduce reduces reduced reducing|줄이다
comparar compara comparou comparando|compare compares compared comparing|비교하다
analisar analisa analisam analisou analisando|analyze analyzes analyzed analyse analyses analysed|분석하다
verificar verifica verificou|check checks checked checking|확인하다
repetir repete repetiu|repeat repeats repeated|반복하다
resolver resolvem resolveu|solve solves solved solving|해결하다
participar participa participam participou|participate participates participated|참여하다
ganhar ganhou ganhando|win wins won winning|이기다
perder perde perdem perdeu perdendo|lose loses lost losing|잃다
proteger protege protegem|protect protects protected|보호하다
`;

// Multiword entries use / between aliases. A label is one learning unit.
// Keep the first Portuguese spelling stable across upgrades and backups.
const HANGUL_EXPRESSIONS = `
# Shipping, messages and submissions
data de envio/data do envio/data de expedição/data de postagem|shipping date/ship date/shipment date/dispatch date/date of shipment/date of dispatch|발송일
data prevista de envio/data prevista para envio/data prevista para o envio/data de envio prevista/previsão de envio/data estimada de envio|estimated shipping date/estimated ship date/expected shipping date/scheduled shipping date|발송 예정일
data e hora de envio/data e hora do envio|dispatch date and time|발송 일시
hora de envio/horário de envio/hora do envio|dispatch time|발송 시각
data de entrega/data da entrega|delivery date/date of delivery|배송일
data prevista de entrega/data prevista para entrega/data prevista para a entrega/data de entrega prevista/previsão de entrega/data estimada de entrega/estimativa de entrega|estimated delivery date/expected delivery date/scheduled delivery date|배송 예정일
data de recebimento/data do recebimento|date of receipt|수령일
data do pedido/data de pedido|order date|주문일
data da compra/data de compra|purchase date/date of purchase|구매일
data de submissão|submission date/date of submission/date submitted|제출일
data de envio da mensagem|sent date/date sent|보낸 날짜
data de transmissão|transmission date|전송일
prazo de envio/prazo para envio|shipping deadline/dispatch deadline|발송 기한
prazo de submissão/prazo para submissão|submission deadline|제출 기한
prazo de entrega/tempo de entrega|delivery time/shipping time|배송 기간
endereço de entrega/endereço de envio/endereço para entrega/endereço para envio|delivery address/shipping address|배송지
endereço de cobrança/endereço de faturamento|billing address|청구지 주소
frete grátis/envio grátis/envio gratuito/entrega grátis/entrega gratuita|free shipping/free delivery|무료 배송
custo de envio/custos de envio/taxa de envio/taxa de entrega/valor do frete/custo do frete/despesas de envio|shipping fee/shipping cost/shipping costs/shipping charges/delivery fee|배송비
forma de envio/método de envio/método de entrega/forma de entrega/tipo de envio/opções de envio|shipping method/delivery method/shipping options|배송 방법
status do envio/status da entrega/status de envio|shipping status/delivery status/shipment status|배송 상태
rastreamento do pedido/rastrear pedido|order tracking|배송 조회
número do pedido/número de pedido|order number/order id|주문 번호
status do pedido/situação do pedido|order status|주문 상태
detalhes do pedido/dados do pedido|order details|주문 상세 정보
código de rastreamento/número de rastreamento/código de rastreio/número de rastreio|tracking number/tracking code|운송장 번호
histórico de pedidos/meus pedidos|order history/my orders|주문 내역
envio de dados/transmissão de dados|data transmission/data transfer|데이터 전송
envio de formulário/envio do formulário|form submission|양식 제출
envio de documentos/envio dos documentos|document submission|서류 제출
caixa de entrada|inbox|받은편지함
caixa de saída|outbox|보낼편지함
mensagens enviadas/itens enviados/emails enviados|sent messages/sent items/sent mail|보낸편지함
endereço de email|email address|이메일 주소
# Payments, accounts and forms
data de pagamento/data do pagamento|payment date/date of payment|결제일
data de vencimento/data do vencimento|due date|만기일
prazo de pagamento|payment due date|납부 기한
forma de pagamento/método de pagamento/meio de pagamento/formas de pagamento|payment method/payment methods/method of payment|결제 수단
status do pagamento/situação do pagamento|payment status|결제 상태
valor total/total do pedido|total amount/order total|총액
preço unitário|unit price|단가
cartão de crédito/cartões de crédito|credit card/credit cards|신용카드
cartão de débito/cartões de débito|debit card/debit cards|직불카드
número do cartão|card number|카드 번호
conta bancária/conta corrente|bank account/checking account|은행 계좌
número da conta|account number|계좌 번호
saldo da conta/saldo disponível|account balance/available balance|계좌 잔액
taxa de juros/taxas de juros|interest rate/interest rates|금리
taxa de câmbio|exchange rate|환율
conta de usuário/conta do usuário/minha conta|user account/my account|계정
configurações da conta/ajustes da conta|account settings|계정 설정
nome de usuário/nome do usuário|user name/username|사용자 이름
nome completo|full name|성명
data de nascimento/data do nascimento|date of birth/birth date|생년월일
número de telefone/número do telefone|phone number/telephone number|전화번호
informações de contato/dados de contato|contact information/contact details|연락처
dados pessoais/informações pessoais|personal data/personal information|개인정보
termos de uso/termos de serviço|terms of use/terms of service|이용 약관
política de privacidade|privacy policy|개인정보 처리방침
# Common interfaces and reading
banco de dados/bancos de dados/base de dados/bases de dados|database/databases|데이터베이스
banco de praça/banco do parque/banco da praça|park bench|벤치
tempo de espera|waiting time/wait time|대기 시간
lista de espera|waiting list|대기자 명단
central de ajuda/centro de ajuda|help center/help centre|고객센터
perguntas frequentes|frequently asked questions|자주 묻는 질문
página inicial|home page/homepage|홈페이지
resultados da pesquisa/resultados de pesquisa/resultados da busca|search results|검색 결과
barra de pesquisa/barra de busca|search bar|검색창
tela inicial|home screen|홈 화면
mensagem de erro|error message|오류 메시지
código de erro|error code|오류 코드
código de verificação/código de confirmação|verification code/confirmation code|인증 코드
data de publicação/data da publicação|publication date/date published|게시일
data de criação/data da criação|creation date/date created|생성일
data de atualização/data da atualização/última atualização|last updated/update date|최종 업데이트
data de início/data inicial|start date|시작일
data de término/data final|end date|종료일
sala de aula|classroom/classrooms|교실
sala de estar|living room/living rooms|거실
fim de semana/finais de semana|weekend/weekends|주말
café da manhã|breakfast|아침 식사
previsão do tempo|weather forecast|일기 예보
estação de trem|train station|기차역
estação de metrô|subway station/metro station|지하철역
passagem de avião/passagem aérea|plane ticket/flight ticket|항공권
ponto de ônibus|bus stop|버스 정류장
cartão de embarque|boarding pass|탑승권
inteligência artificial|artificial intelligence|인공 지능
rede social/redes sociais|social network/social networks|소셜 네트워크
idioma original/língua original|original language/source language|원어
língua materna/idioma materno|native language/mother tongue|모국어
hora de dormir|bedtime|취침 시간
pedido de desculpas||사과
pedido de ajuda|request for help|도움 요청
por favor|please|부탁합니다
obrigado pela ajuda/obrigada pela ajuda|thanks for your help|도와주셔서 감사합니다
`;
