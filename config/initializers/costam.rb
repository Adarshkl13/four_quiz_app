# config/initializers/costam.rb
# === Quiz Limits ===
DAILY_QUIZ_LIFETIME_LIMIT = ENV.fetch("DAILY_QUIZ_LIFETIME_LIMIT", 100).to_i
QP_LIFETIME_LIMIT         = ENV.fetch("QP_LIFETIME_LIMIT", 500).to_i

# === Feature Flags ===
ENV['ENABLE_HINDI_QUIZ'] ||= "true"
ENABLE_HINDI_QUIZ = ActiveModel::Type::Boolean.new.cast(ENV['ENABLE_HINDI_QUIZ'])

# === Website Branding ===
ENV['WEBSITE_TITLE']        = "Your UPSC Journey Starts Here Clear Prelims"
ENV['WEBSITE_SUB_TITLE']    = "Simplify your UPSC prep with focused, concept-based Questions."
ENV['WEBSITE_FOOTER_TEXT']  = "UPSC Core Empowering UPSC & Competitive Exam Preparation"
ENV['WEBSITE_LOGO']         = "Group 129.png"
ENV['WEBSITE_INSTAGRAM_URL']= "https://www.instagram.com/UPSCCore/"
ENV['WEBSITE_TWITTER_URL']  = "https://x.com/UPSCCore"
ENV['WEBSITE_LINKEDIN_URL'] = "https://www.linkedin.com/company/UPSCCore"

# === English Question Generation ===
ENV["QUESTION_TARGET_PER_RUN"] = "40"
ENV["QUESTION_BATCH_SIZE"]     = "2"
ENV["QUESTION_TOPICS"]         = "Indian Polity and Governance,History and Culture,Geography,Economics and Social Development,Science and Technology,Environment and Ecology,Current Affairs,Art and Culture"
ENV["QUESTION_PAPERS"]         = "Paper I – General Studies,Paper II – CSAT"

# === Hindi Question Generation ===
ENV["HINDI_QUESTION_TARGET_PER_RUN"] = "20"
ENV["HINDI_QUESTION_BATCH_SIZE"]     = "2"
ENV["HINDI_QUESTION_TOPICS"]         = "भारतीय राजव्यवस्था और शासन,इतिहास और संस्कृति,भूगोल,अर्थव्यवस्था और सामाजिक विकास,विज्ञान और प्रौद्योगिकी,पर्यावरण और पारिस्थितिकी,समसामयिक घटनाएँ,कला और संस्कृति"
ENV["HINDI_QUESTION_PAPER"]          = "Paper I – General Studies (Hindi)"

# === English “Top 200” (Most Asked) Questions ===
ENV["EN_FAQ_TARGET_PER_RUN"] = "20"
ENV["EN_FAQ_BATCH_SIZE"]     = "2"
ENV["EN_FAQ_PAPER"]          = "Paper I – General Studies"
ENV["EN_FAQ_TOPIC"]          = "Top 200 frequently asked questions for UPSC Prelims based on past papers; focus on repeated patterns, high-yield core concepts, and exam favorites."

# === Hindi “Top 200” (Most Asked) Questions ===
ENV["HI_FAQ_TARGET_PER_RUN"] = "20"
ENV["HI_FAQ_BATCH_SIZE"]     = "2"
ENV["HI_FAQ_PAPER"]          = "Paper I – General Studies (Hindi)"
ENV["HI_FAQ_TOPIC"]          = "पिछले वर्षों के प्रश्नपत्रों के आधार पर बार-बार पूछे जाने वाले उच्च-उपज विषयों और आवर्ती पैटर्न पर केन्द्रित ‘टॉप 200’ प्रश्न."



ENV["TOP_100_ENGLISH_QUESTION"] = "Top 100 UPSC Questions"
ENV["TOP_200_ENGLISH_QUESTION"] = "Top 200 UPSC Questions"
ENV["TOP_100_HINDI_QUESTION"] = "UPSC शीर्ष 100 प्रश्न"
ENV["TOP_200_HINDI_QUESTION"] = "UPSC शीर्ष 200 प्रश्न"

ENV["TOP_Q100_ENGLISH_QUESTION"] = "Top UPSC Questions"
ENV["TOP_Q200_ENGLISH_QUESTION"] = "Top UPSC Questions"
ENV["TOP_Q100_HINDI_QUESTION"] = "UPSC शीर्ष प्रश्न"
ENV["TOP_Q200_HINDI_QUESTION"] = "UPSC शीर्ष रश्न"


ENV["ABOUT_PAGE"] = "about_path"
ENV["PRIVACY_POLICY_PAGE"] = "privacy_policy_path"
ENV["TERMS_OF_SERVICE_PAGE"] = "terms_of_service_path"
