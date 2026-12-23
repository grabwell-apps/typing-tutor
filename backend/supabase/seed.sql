-- Starter texts for the Grabwell Typing Tutor online library. All written for Grabwell Typing Tutor.
-- Loaded by `supabase db reset` locally; on a hosted project run this file once in the SQL editor
-- (or `psql "$DATABASE_URL" -f supabase/seed.sql`).

insert into public.library_texts (slug, title, level, category, language, published, body) values

('morning-market', 'The Morning Market', 'beginner', 'Everyday', 'en', true,
'The market opens before the town wakes up. By six the first vans are parked in a row, and the sellers lift
crates of apples, pears and bright red peppers onto their tables. A baker sets out round loaves that are still
warm. The fish stall smells of salt and ice. People come early for the best choice, carrying cloth bags and
talking quietly. A small boy helps his mother count coins at the flower stand. By nine the square is busy and
loud, and the coffee cart has a line of ten people. By noon most tables are half empty, and the sellers sit
for a moment in the sun before they pack up and drive home.'),

('lost-umbrella', 'The Lost Umbrella', 'beginner', 'Everyday', 'en', true,
'I have lost more umbrellas than I can count. I leave them on buses, in cafes and once, somehow, in a shoe
shop. Each time I promise to be more careful, and each time the next rainy day proves me wrong. Last week I
bought a bright yellow one, thinking that nobody could forget something so loud. It worked for six days. On
the seventh day the sun came out while I was at the library, and I walked home happy and dry, with empty
hands. The next morning the librarian waved it at me from her desk. It seems the colour did help after all,
just not in the way I planned.'),

('night-sky', 'Reading the Night Sky', 'beginner', 'Science', 'en', true,
'On a clear night far from city lights, you can see a few thousand stars with your eyes alone. They are not
spread evenly. Some gather in bright patterns, and people have named these shapes for as long as stories have
been told. The easiest place to start is a group that looks like a pan with a long handle. Follow the two
stars at the end of the pan upward, and you reach a fairly bright star that hardly moves through the night.
Sailors used it to find north. Once you know a few shapes, the sky stops being a jumble and becomes a map you
can read.'),

('bees-at-work', 'Bees at Work', 'intermediate', 'Nature', 'en', true,
'A honeybee colony behaves like a single, careful creature. Young workers stay inside, cleaning cells, feeding
larvae and building comb from wax they make in their own bodies. Older bees become foragers, flying up to a few
kilometres to collect nectar and pollen. When a forager finds a rich patch of flowers, she returns and performs
a short dance on the comb. The angle of the dance tells the others which direction to fly, relative to the
sun, and its length hints at the distance. In this way a colony can shift its whole effort toward the best food
within an hour. Nobody is in charge; good decisions emerge from thousands of small ones.'),

('spreadsheet-habits', 'Good Spreadsheet Habits', 'intermediate', 'Business', 'en', true,
'Most spreadsheet mistakes are not about formulas; they are about habits. Keep raw data on one sheet and
calculations on another, so you never type over the numbers you started with. Give every column a clear
header and one kind of value: dates in one, amounts in the next, never both. Avoid typing a number into the
middle of a formula, because next month nobody will remember why it was 1.07. Put such values in a labelled
cell and refer to it instead. Finally, add a simple check, such as a total that should match a figure from
another report. When the two disagree, you learn about the problem before your reader does.'),

('rivers-and-deltas', 'Rivers and Deltas', 'intermediate', 'Science', 'en', true,
'A river carries more than water. Every year it moves tonnes of sand, silt and clay from mountains toward the
sea. Where the current is fast, the river can lift heavy grains; where it slows, it lets them fall. At the
mouth of a large river, the flow meets still water and nearly stops, so the river drops its load and builds
new land. Over centuries this land spreads into a fan of channels called a delta. The soil there is rich,
which is why so many farms and cities grow on deltas. The same soft ground, however, sinks slowly and floods
easily, so living there has always meant working with the water rather than against it.'),

('workshop-notes', 'A Letter to New Volunteers', 'intermediate', 'Everyday', 'en', true,
'Welcome to the repair cafe! On the first Saturday of each month, we open the community hall from ten until
two, and neighbours bring things that have stopped working: lamps, toasters, bicycles, jackets with broken
zips. Our job is not just to fix them, but to fix them together, so the owner learns a little along the way.
Please arrive by half past nine to set up the tables and the tool boxes. Safety comes first; if you are not
sure about anything electrical, ask one of the team leads. Write each repair on the log sheet, even when it
fails. Those notes help us plan, and they make a good story at the end of the year.'),

('origins-of-paper', 'The Long Journey of Paper', 'advanced', 'History', 'en', true,
'For most of human history, writing surfaces were either precious or awkward: clay tablets, wax boards, animal
skins and strips of bamboo. Paper changed that. Early papermakers pounded plant fibres in water until they
separated, then lifted a thin, even layer onto a fine screen and let it dry. The result was light, cheap and
easy to fold, store and carry. Over many centuries the technique travelled along trade routes, reaching mills
that harnessed rivers to beat the fibres. Each step lowered the price, and cheaper paper meant more letters,
ledgers, maps and books. It is hard to imagine printing, banking or modern science growing as quickly without
it; a humble sheet quietly reshaped how knowledge moved.'),

('quiet-engineering', 'The Quiet Engineering of Elevators', 'advanced', 'Science', 'en', true,
'An elevator seems simple: a box goes up, a box goes down. Yet the modern lift is a careful balance of forces.
Most traction elevators hang the car on steel ropes that pass over a grooved wheel at the top of the shaft and
down to a heavy counterweight. Because the counterweight roughly matches the car plus an average load, the
motor only lifts the difference, which saves a remarkable amount of energy. Below the car, safety brakes wait
for any sign of overspeed; if the car moves too fast, a governor trips and wedges clamp onto the guide rails.
Meanwhile, software groups calls from different floors, deciding which car should answer so that nobody waits
too long and no car travels empty for nothing.'),

('numbers-in-the-news', 'Numbers in the News', 'advanced', 'Numbers', 'en', true,
'A headline announced that sales of bicycles rose by 40% in 2025, from 1,250 to 1,750 units a month in one
city. That sounds dramatic, but the context matters. The same city sold 2,100 bikes a month in 2019, so the
recent rise is a partial recovery, not a boom. Percentages can mislead in both directions: a fall of 50%
followed by a rise of 50% does not bring you back to where you started; it leaves you at 75%. When you read a
figure, ask three questions. Compared with what? Over which period? And how big is the base? A rise of 200%
from 3 to 9 complaints is real, but it is also just six letters.'),

('mercado-de-la-manana', 'El mercado de la mañana', 'beginner', 'Everyday', 'es', true,
'El mercado abre antes de que el pueblo despierte. A las seis llegan las primeras furgonetas y los vendedores
colocan cajas de manzanas, peras y pimientos rojos sobre las mesas. Un panadero saca hogazas redondas que
todavía están calientes. La gente llega temprano para elegir lo mejor, con bolsas de tela y hablando en voz
baja. A mediodía casi todas las mesas están medio vacías y los vendedores descansan un momento al sol.'),

('draft-not-published', 'Draft: Not Ready Yet', 'beginner', 'Everyday', 'en', false,
'This text is a draft. It is stored in the library but not published, so the app must never download it. It
exists to check that the read policy hides unpublished rows from the public key.');
