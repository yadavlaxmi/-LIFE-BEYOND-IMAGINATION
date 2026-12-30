#!/usr/bin/env python3
"""Source of game/data/content.json. Edit here, then run: python3 data/make_content.py"""
import json, os
P = lambda id, name, o=0, c=24, sells=(), **k: dict(id=id, name=name, open=o, close=c, sells=list(sells), **k)
TEA = ["cutting", "chai", "bun_maska", "maggi", "samosa", "biscuits"]
places = [
    P("home", "Your rented room"), P("cafe", "Chai Adda", 7, 23, ["chai", "coffee", "samosa", "thali", "water"], fictional=True),
    P("shop", "Gumti General Store", 9, 21, ["water", "fruit", "biscuits", "kurta", "shirt"], fictional=True),
    P("office", "Swaroop Nagar Business Centre", 8, 20, closed_sunday=True, fictional=True),
    P("bank", "Ganga Sahakari Bank", 10, 17, closed_sunday=True, fictional=True),
    P("library", "Moti Jheel Reading Room", 8, 21, fictional=True),
    P("school", "Arya Vidya Coaching", 7, 20, closed_sunday=True, fictional=True),
    P("hospital", "LLR Hospital"), P("park", "Moti Jheel park", 5, 22), P("temple", "JK Temple", 5, 22), P("motors", "Gumti Motors and petrol", 6, 23, fictional=True), P("mycafe", "Your cafe", fictional=True),
    P("tapri", "Pandit ji ki tapri", 6, 23, TEA, fictional=True), P("tapri_lane", "Coaching lane tapri", 6, 22, TEA, fictional=True),
    P("metro", "Moti Jheel metro station", 6, 22), P("road_kalyanpur", "GT Road to Kalyanpur")]
K = lambda *a, **k: P(*a, area="kalyanpur", **k)
places += [
    K("dhaba", "GT Road Dhaba", 6, 24, ["chai", "samosa", "thali", "water"], fictional=True), K("mart", "Kalyanpur Mart", 9, 22, ["water", "fruit", "biscuits", "kurta", "shirt"], fictional=True),
    K("tapri_gate", "IIT gate tapri", 6, 24, TEA, fictional=True),
    K("lab", "Vidya Robotics Lab", 8, 20, closed_sunday=True, fictional=True), K("klib", "P K Kelkar Library", 8, 24),
    K("iit_ground", "IIT PE Ground", 5, 22), K("motors2", "Kalyanpur Motors and petrol", 6, 23, fictional=True),
    K("metro_iit", "IIT Kanpur metro station", 6, 22), K("metro_kalyanpur", "Kalyanpur metro station", 6, 22), K("road_city", "GT Road to Swaroop Nagar")]
items = [dict(id=a, name=b, price=c, effects=d, minutes=m, **k) for a, b, c, d, m, k in [
    ("chai", "Kulhad chai", 15, dict(thirst=12, energy=6, happiness=4), 10, {}),
    ("cutting", "Cutting chai", 10, dict(thirst=8, energy=5, happiness=3), 6, {}),
    ("bun_maska", "Bun maska", 25, dict(hunger=16, happiness=4), 8, {}),
    ("maggi", "Plate of Maggi", 45, dict(hunger=30, happiness=6), 12, {}),
    ("coffee", "Filter coffee", 60, dict(thirst=10, energy=14, happiness=3), 12, {}),
    ("samosa", "Samosa plate", 30, dict(hunger=20, happiness=4, health=-1), 10, {}),
    ("thali", "Veg thali", 120, dict(hunger=60, thirst=15, happiness=5, health=2), 25, {}),
    ("water", "Water bottle", 20, dict(thirst=45), 2, {}),
    ("fruit", "Seasonal fruit", 60, dict(hunger=22, thirst=8, health=4), 6, {}),
    ("biscuits", "Biscuit packet", 10, dict(hunger=10), 4, {}),
    ("kurta", "Cotton kurta", 650, dict(happiness=8), 15, dict(outfit="kurta")),
    ("shirt", "Formal shirt", 800, dict(happiness=8), 15, dict(outfit="shirt"))]]
education = {k: dict(name=n, rank=r) for r, (k, n) in enumerate([("class12", "Class 12"), ("diploma", "Diploma"), ("graduate", "Bachelor's degree"), ("postgraduate", "Master's degree")])}
skills = dict(programming="Programming", data="Data and maths", teaching="Teaching", medicine="Nursing care", business="Business", cooking="Cooking", writing="Writing", communication="Communication", fitness="Fitness", design="Design")
def C(id, name, company, place, edu, salary, start, hours, sk, levels, topics, kw, q):
    return dict(id=id, name=name, company=company, place=place, education=edu, salary=salary, start=start, hours=hours, skills=sk, levels=levels, topics=topics, keywords=kw, questions=q)
careers = [
 C("software", "software developer", "Ghat Software", "office", "graduate", 38000, 10, 8, dict(programming=35, communication=15), ["Junior Developer", "Developer", "Senior Developer", "Tech Lead"], ["software", "coding", "developer", "programming", "programmer", "सॉफ्टवेयर", "कोडिंग"], ["code", "test", "bug", "debug", "api", "database", "project", "git", "users", "python", "java", "javascript", "logs"], ["A page works on your machine but fails for customers. What do you do first?", "Tell me about a project you built and one mistake you made in it."]),
 C("data", "data analyst", "Doab Analytics", "office", "graduate", 34000, 10, 8, dict(data=35, communication=15), ["Data Analyst", "Senior Analyst", "Data Scientist"], ["data", "analyst", "ai engineer", "machine learning", "डेटा"], ["data", "clean", "average", "chart", "sql", "excel", "python", "missing", "compare", "outlier", "question", "model"], ["Sales fell 20% last month. How would you find out why?", "How do you handle missing or wrong data?"]),
 C("teacher", "teacher", "Arya Vidya Coaching", "school", "graduate", 24000, 9, 7, dict(teaching=30, communication=25), ["Assistant Teacher", "Teacher", "Head of Department"], ["teacher", "teaching", "tutor", "professor", "शिक्षक", "टीचर", "पढ़ाना"], ["students", "class", "example", "explain", "patience", "practice", "lesson", "homework", "parents", "doubt"], ["A student has stopped answering in class. What do you do?", "Explain fractions to me as if I were ten."]),
 C("nurse", "nurse", "LLR Hospital", "hospital", "diploma", 26000, 8, 9, dict(medicine=35, communication=15), ["Staff Nurse", "Senior Nurse", "Ward In-charge"], ["nurse", "nursing", "hospital job", "नर्स"], ["patient", "calm", "doctor", "record", "clean", "check", "family", "safety", "shift", "listen"], ["A patient's family is shouting at you. What do you do?", "Two patients call you at the same time. How do you choose?"]),
 C("barista", "cafe worker", "Chai Adda", "cafe", "class12", 14000, 8, 8, dict(cooking=12, communication=10), ["Cafe Helper", "Cook", "Shift Manager"], ["cafe job", "chef", "cook", "cooking", "waiter", "शेफ", "कुक"], ["clean", "customer", "order", "fresh", "fast", "smile", "team", "rush", "kitchen", "taste"], ["It's 6 pm, ten people are waiting and the milk is finished. What now?", "A customer says the chai is bad. What do you say?"]),
 C("retail", "shop assistant", "Gumti General Store", "shop", "class12", 13000, 10, 9, dict(business=10, communication=12), ["Shop Assistant", "Floor Supervisor", "Store Manager"], ["shop job", "shopkeeper", "retail", "sales", "दुकान"], ["customer", "stock", "price", "bill", "help", "count", "honest", "display", "discount"], ["A customer wants something you don't have. What do you do?", "The cash is Rs 200 short at closing. What do you do?"]),
 C("bank", "bank clerk", "Ganga Sahakari Bank", "bank", "graduate", 30000, 10, 7, dict(business=28, data=15, communication=18), ["Clerk", "Officer", "Branch Manager"], ["bank job", "banking", "clerk", "accountant", "बैंक"], ["customer", "form", "check", "verify", "rules", "careful", "account", "fraud", "record", "polite"], ["Someone asks you for another person's account balance. What do you do?", "How do you avoid mistakes when it's crowded?"]),
 C("journalist", "journalist", "Kanpur Samvaad", "office", "graduate", 25000, 10, 8, dict(writing=32, communication=25), ["Reporter", "Senior Reporter", "Editor"], ["journalist", "reporter", "news", "journalism", "पत्रकार"], ["source", "facts", "verify", "interview", "story", "people", "deadline", "truth", "write", "public"], ["You hear a rumour about a school closing. How do you report it?", "What story about this neighbourhood should be told?"]),
 C("designer", "designer", "Doab Studio", "office", "diploma", 27000, 10, 8, dict(design=32, communication=15), ["Junior Designer", "Designer", "Art Director"], ["designer", "graphic", "design", "डिज़ाइनर"], ["user", "colour", "color", "layout", "sketch", "feedback", "font", "brand", "simple", "client"], ["A client says 'make it pop'. What do you ask?", "How do you know when a design is finished?"]),
 C("coach", "fitness coach", "Moti Jheel Fitness Club", "park", "class12", 18000, 6, 6, dict(fitness=35, communication=15), ["Trainer", "Senior Coach", "Head Coach"], ["coach", "gym", "trainer", "fitness", "sports job", "कोच", "जिम"], ["warm", "safe", "injury", "goal", "slow", "form", "rest", "plan", "diet", "motivate"], ["A beginner wants to lose 10 kg in two weeks. What do you say?", "Someone feels knee pain while running. What do you do?"]),
 C("research", "research assistant", "Vidya Robotics Lab", "lab", "graduate", 32000, 9, 8, dict(programming=25, data=25, writing=12), ["Research Assistant", "Research Associate", "Project Scientist"], ["research", "researcher", "robotics", "scientist", "रिसर्च", "शोध"], ["test", "measure", "data", "question", "repeat", "notes", "result", "wrong", "sensor", "robot", "compare", "paper"], ["Your experiment gives a different result each time. What do you do?", "Explain a robot to someone who has never seen one."])]
interview = dict(opening="Tell me about yourself. Why this job?", good_words=["because", "learn", "team", "improve", "responsible", "example", "first", "then", "ask", "experience", "kyunki", "seekhna", "क्योंकि", "सीखना"],
 recruiters=[dict(name="Meenakshi Rao", style="friendly", strict=-0.03, hello="Hello, come in, please sit. Did you find the place easily? Let's just talk.", late="You're a little late, but never mind.", good="That's a lovely answer.", ok="Okay, I see. Let's go on.", weak="Take your time. Say a little more next time."),
  dict(name="Devendra Bajpai", style="strict", strict=0.05, hello="Sit. I have fifteen minutes. Be precise.", late="And you are late. I have noted it.", good="Good. That is a proper answer.", ok="Hm. Acceptable.", weak="That does not answer my question."),
  dict(name="Farah Siddiqui", style="practical", strict=0.0, hello="Hi! I care about how you think, not perfect English. Hindi is fine too.", late="Traffic at Gumti, right? Start earlier next time.", good="Nice, I can picture you doing this.", ok="Fair enough.", weak="I was hoping for a real example.")])
backgrounds = [dict(id="student", name="Fresh graduate", desc="Some skills, very little money.", cash=1500, bank=6000, skills=dict(programming=20, data=18, communication=14)),
 dict(id="worker", name="Working family", desc="You know people and kitchens. Little saved.", cash=2500, bank=4000, skills=dict(cooking=18, business=14, communication=20, fitness=15)),
 dict(id="creative", name="Small-town creative", desc="You write and design. Money is tight.", cash=1200, bank=5000, skills=dict(writing=24, design=24, communication=14)),
 dict(id="comfortable", name="Comfortable family", desc="More savings, less experience.", cash=6000, bank=30000, skills=dict(communication=16, business=12))]
def J(id, name, place, start, hours, ages, field=""): return dict(id=id, name=name, place=place, start=start, hours=hours, age=ages, field=field)
jobs = [J("student", "college student", "school", 9, 6, [18, 24]), J("teacher", "teacher", "school", 8, 7, [26, 58], "teacher"), J("shopkeeper", "shopkeeper", "shop", 9, 11, [28, 62], "retail"),
 J("doctor", "doctor", "hospital", 9, 8, [30, 60]), J("nurse", "nurse", "hospital", 8, 9, [23, 50], "nurse"), J("engineer", "software engineer", "office", 10, 8, [23, 42], "software"),
 J("analyst", "data analyst", "office", 10, 8, [23, 40], "data"), J("clerk", "bank clerk", "bank", 10, 7, [25, 58], "bank"), J("journalist", "journalist", "office", 10, 8, [24, 50], "journalist"),
 J("designer", "designer", "office", 11, 8, [22, 40], "designer"), J("coach", "fitness coach", "park", 6, 6, [22, 45], "coach"), J("cook", "cook", "cafe", 8, 9, [20, 55], "barista"),
 J("waiter", "cafe staff", "cafe", 12, 9, [19, 35], "barista"), J("priest", "temple caretaker", "temple", 6, 10, [35, 70]), J("retired", "retired railway employee", "park", 7, 2, [60, 75]),
 J("seeker", "job seeker", "library", 10, 6, [20, 30]), J("musician", "tabla player", "temple", 16, 4, [20, 60]), J("metro", "metro station staff", "metro", 7, 9, [22, 45])]
named = [dict(name=n, g=g, job_id=j) for n, g, j in [("Rahul Verma", "m", "engineer"), ("Priya Sharma", "f", "teacher"), ("Aman Singh", "m", "coach"), ("Neha Gupta", "f", "analyst"), ("Arjun Mishra", "m", "student"), ("Riya Srivastava", "f", "journalist"), ("Ankit Yadav", "m", "waiter"), ("Pooja Tiwari", "f", "nurse"), ("Aditya Pandey", "m", "clerk"), ("Sneha Singh", "f", "designer")]]
population = dict(count=360, zones=30, named=named, jobs=jobs, styles=["cheerful", "reserved", "witty", "blunt"],
 first_m="Rohan Vikas Sandeep Imran Karan Deepak Manish Suresh Faizan Harpreet Nitin Gaurav Ramesh Shivam Yusuf Mohit Alok Prakash Tarun Vivek".split(),
 first_f="Kavita Shreya Ayesha Nandini Simran Anjali Sunita Rekha Zoya Divya Meera Swati Farheen Komal Lakshmi Tanvi Usha Ishita Garima Bhavna".split(),
 last="Verma Sharma Singh Gupta Mishra Srivastava Yadav Tiwari Pandey Khan Ansari Shukla Dixit Kushwaha Katiyar Awasthi Saxena Trivedi Kaur Nigam".split(),
 goals=["to open a small business", "to buy a house for my parents", "to travel to the mountains", "to learn a new skill this year", "to see my family settled", "to write a book about Kanpur", "to run a half marathon"],
 evening=["cafe", "park", "temple", "shop", "tapri", "park"])
# A district's people use its own cafe, shop, park and so on. "local" maps the usual ids to that district's places.
districts = dict(swaroop=dict(name="Swaroop Nagar, Moti Jheel and Gumti", garage="motors", arrive="home"),
 kalyanpur=dict(name="Kalyanpur and IIT Kanpur", garage="motors2", arrive="metro_iit", count=140, zones=28, zone="home_zone_k", local=dict(tapri="tapri_gate", cafe="dhaba", shop="mart", park="iit_ground", temple="iit_ground"),
  evening=["dhaba", "iit_ground", "mart", "tapri_gate", "iit_ground"],
  jobs=[J("iit_student", "IIT student", "klib", 9, 8, [18, 24]), J("iit_student", "IIT student", "klib", 11, 8, [18, 26]), J("researcher", "robotics researcher", "lab", 9, 8, [23, 45], "research"), J("engineer", "software engineer", "lab", 10, 8, [23, 40], "software"),
   J("cook", "dhaba cook", "dhaba", 7, 9, [22, 55]), J("waiter", "dhaba staff", "dhaba", 13, 9, [19, 35]), J("shopkeeper", "shopkeeper", "mart", 9, 11, [25, 60]), J("coach", "athletics coach", "iit_ground", 6, 6, [25, 50], "coach"),
   J("metro", "metro station staff", "metro_iit", 7, 9, [22, 45]), J("driver", "auto-rickshaw driver", "metro_kalyanpur", 8, 11, [21, 55]), J("seeker", "job seeker", "klib", 10, 6, [20, 30])]))
# Kilometres along the line, and the two ends of GT Road.
metro = [dict(id="metro_iit", km=0), dict(id="metro_kalyanpur", km=.7), dict(id="metro", km=7.8)]
roads = dict(road_kalyanpur=dict(to="road_city", km=5.4), road_city=dict(to="road_kalyanpur", km=5.4))
interests = ["cricket", "music", "films", "food", "books", "technology", "fitness", "travel", "photography", "history"]
R = lambda en, hg, hi: {"en": en, "hinglish": hg, "hi": hi}
replies = {
 "greeting": R(["Hello! How's your day going?", "Hi! Nice to see a new face around here."], ["Namaste ji! Kaise hain aap?", "Hello! Aaj idhar kaise?"], ["नमस्ते! आप कैसे हैं?", "नमस्ते जी, आज इधर कैसे?"]),
 "how": R(["I'm good, thanks. Busy as a {job}, you know. And you?", "Doing well! What are you up to today?"], ["Main badhiya hoon! {place} mein hoon abhi. Aap batao?", "Sab theek hai. Aap kya kar rahe ho aajkal?"], ["मैं ठीक हूँ, धन्यवाद। आप बताइए?", "सब बढ़िया! आज का क्या प्लान है?"]),
 "name": R(["I'm {name}. I'm a {job}."], ["Mera naam {name} hai. Main {job} hoon."], ["मेरा नाम {name} है।"]),
 "occupation": R(["I'm a {job}. It keeps me busy, but I like it.", "I work as a {job}. My real dream is {goal}."], ["Main {job} hoon. Kaam zyada hai, par maza aata hai."], ["मैं {job} हूँ। काम ज़्यादा है, पर अच्छा लगता है।"]),
 "job": R(["What kind of work are you looking for?", "Jobs are out there. Which field do you like?"], ["Kis tarah ka kaam dhoondh rahe ho?", "Naukri mil jayegi. Kis field mein interest hai?"], ["आप किस तरह का काम ढूँढ रहे हैं?"]),
 "topic": R(["{topic}? Good choice. Check the Jobs app, and study at the reading room before you apply.", "To be a {topic} you need to practise first. Once people trust you, ask them for a referral."], ["{topic}? Badhiya! Pehle reading room mein padhai karo, phir Jobs app se apply karo.", "Accha field hai. Pehle skill badhao, phir kisi se referral maango."], ["{topic}? बहुत बढ़िया! पहले रीडिंग रूम में पढ़ाई कीजिए, फिर Jobs ऐप से आवेदन कीजिए।"]),
 "help_yes": R(["Of course. I've put in a word. Check your notifications.", "Done. Don't let me down!"], ["Haan bilkul, maine baat kar di hai. Phone dekho.", "Ho gaya! Ab mehnat aapki."], ["हाँ बिल्कुल, मैंने बात कर दी है। अपना फ़ोन देखिए।"]),
 "help_no": R(["I'd like to help, but I hardly know you yet. Let's talk more first."], ["Madad kar{a} dunga jaisi baat nahi, par abhi hum ek dusre ko zyada jaante nahi."], ["मदद करना चाहत{aa} हूँ, पर अभी हम एक-दूसरे को ज़्यादा जानते नहीं।"]),
 "help_unknown": R(["Sure, what do you need? Tell me which kind of work you want."], ["Haan bolo, kis cheez mein madad chahiye? Kaunsa kaam dhoondh rahe ho?"], ["हाँ बताइए, किस काम में मदद चाहिए?"]),
 "contact_yes": R(["Sure, take my number. Message me any time."], ["Haan, number le lo. Kabhi bhi message karna."], ["हाँ, नंबर ले लीजिए। कभी भी संदेश भेजिए।"]),
 "contact_no": R(["Hmm, not yet. Let's get to know each other first, or check your contacts."], ["Abhi nahi, pehle thodi jaan pehchaan ho jaye. Contacts bhi dekh lo."], ["अभी नहीं, पहले थोड़ी जान-पहचान हो जाए।"]),
 "invite_yes": R(["I'd love to! See you then. Don't be late."], ["Haan chalo! Time pe aana."], ["हाँ, चलते हैं! समय पर आइएगा।"]),
 "invite_no": R(["Maybe another time. Let's chat a bit more first."], ["Abhi nahi, phir kabhi. Pehle thodi baat toh kar lein."], ["अभी नहीं, फिर कभी।"]),
 "interests": R(["I'm into {interest}. What about you?"], ["Mujhe {interest} pasand hai. Aapko?"], ["मुझे {interest} पसंद है। आपको?"]),
 "goal": R(["Honestly? My dream is {goal}."], ["Sach bataun? Mera sapna hai {goal}."], ["सच कहूँ? मेरा सपना है: {goal}।"]),
 "city": R(["Kanpur is loud and warm. Go to Moti Jheel in the evening, and see JK Temple lit up at night.", "The metro runs from Moti Jheel to IIT Kanpur. An auto will take you anywhere."], ["Kanpur ki baat hi alag hai! Shaam ko Moti Jheel jao, aur raat mein JK Temple dekho."], ["कानपुर की बात ही अलग है! शाम को मोती झील जाइए और रात में जेके मंदिर देखिए।"]),
 "remember": R(["Of course I remember, {player}. You told me: {memory}."], ["Haan {player}, yaad hai. Aapne bataya tha: {memory}."], ["हाँ {player}, याद है।"]),
 "remember_empty": R(["Your face, yes. But you haven't told me much about yourself."], ["Chehra yaad hai, par aapne apne baare mein zyada bataya nahi."], ["चेहरा याद है, पर आपने अपने बारे में ज़्यादा बताया नहीं।"]),
 "praise": R(["That's kind of you. Thank you!"], ["Arre, shukriya! Accha laga sunke."], ["अरे, शुक्रिया! सुनकर अच्छा लगा।"]),
 "thanks": R(["You're welcome."], ["Arre, isme thanks kaisa."], ["कोई बात नहीं।"]),
 "sorry": R(["It's okay. Thank you for saying it."], ["Koi baat nahi. Bola, yahi badi baat hai."], ["कोई बात नहीं।"]),
 "insult": R(["Watch how you talk to me.", "That's rude. I don't need this."], ["Tameez se baat karo.", "Aise baat mat karo mujhse."], ["तमीज़ से बात कीजिए।"]),
 "bye": R(["See you around, {player}."], ["Chalo, phir milte hain!"], ["चलिए, फिर मिलते हैं!"]),
 "default": R(["I'm not sure I follow. Tell me more?", "Hmm, interesting. Why do you say that?"], ["Accha? Thoda aur batao.", "Samjha nahi, phir se bolo?"], ["अच्छा? थोड़ा और बताइए।"])}
replies["help_no"]["hinglish"] = ["Madad karna chaht{a} hoon, par abhi hum ek dusre ko zyada jaante nahi."]
flavour = dict(cheerful=R(["Haha!", "Oh wow!"], ["Arre waah!", "Haha!"], ["अरे वाह!"]), reserved=R(["Hmm.", "Well..."], ["Ji.", "Hmm."], ["जी।"]), witty=R(["Ah, the big question.", "Breaking news:"], ["Dekho bhai,", "Kanpuria style mein bolun toh,"], ["देखिए जनाब,"]), blunt=R(["Look,", "Straight answer:"], ["Seedhi baat:", "Suno,"], ["सीधी बात:"]))
messages = ["Kya chal raha hai? Long time!", "Moti Jheel is so nice this evening. You should come out.", "How was your day?", "Aaj chai bahut acchi bani thi. Thought of you.", "All good with you? Tell me if you need anything."]
calls = dict(
 tapri=["Oye {player}! Kahan hai? Tapri pe aa ja, garam chai ready hai!", "Hello {player}? Bahut din ho gaye yaar. Come to the tapri, chai is on me.", "{player}, abhi free hai? Let's sit at the tapri for a bit. I have news."],
 park=["{player}! The weather is too good to stay in. Park chalein?", "Hello {player}, come for a walk in the park? Thoda ghoom ke aate hain."],
 chat=["Hello {player}! Kuch nahi, bas aise hi phone kiya. How are you?", "{player}! Match dekha kal? What a finish! Aur bata, sab theek?", "Hi {player}, I was just thinking of our old days. Kya chal raha hai?"])
vehicles = [dict(id=i, name=n, kind=k, price=p, rent=r, tank=t, kmpl=e, top=s, wear=w) for i, n, k, p, r, t, e, s, w in [
    ("scooter_used", "Used scooter", "scooter", 18000, 200, 5, 42, 14, 1.6), ("scooter_new", "New scooter", "scooter", 78000, 0, 6, 50, 17, .8),
    ("bike_used", "Used motorcycle", "bike", 34000, 300, 10, 55, 19, 1.5), ("bike_new", "New motorcycle", "bike", 92000, 0, 11, 60, 23, .7),
    ("car_used", "Used hatchback", "car", 145000, 900, 35, 15, 22, 1.4), ("car_new", "New hatchback", "car", 480000, 0, 37, 20, 26, .7)]]
units = [dict(id="unit_lake", name="Moti Jheel lakeside unit", rent=4500, footfall=1.3), dict(id="unit_gumti", name="Gumti market unit", rent=3200, footfall=1.05), dict(id="unit_lane", name="Coaching lane unit", rent=1900, footfall=.75),
 dict(id="unit_gate", name="IIT gate unit", rent=3800, footfall=1.2, area="kalyanpur")]
out = dict(districts=districts, metro=metro, roads=roads, vehicles=vehicles, units=units, petrol=98, places=places, items=items, education=education, skills=skills, careers=careers, interview=interview, backgrounds=backgrounds, population=population, interests=interests, replies=replies, flavour=flavour, messages=messages, calls=calls)
path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "game", "data", "content.json")
json.dump(out, open(path, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
print("content.json:", len(careers), "careers,", len(jobs), "NPC jobs,", population["count"], "people")
