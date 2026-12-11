from pydantic import BaseModel, Field


class WordModel(BaseModel):
    id: str
    spelling: str
    phonetic: str
    part_of_speech: str
    meaning: str
    example: str
    example_translation: str
    tag: str
    is_reviewed: bool
    is_new: bool = False


class LearnWordModel(WordModel):
    is_reviewed_today: bool


class LearnModel(BaseModel):
    goal: int
    words: list[LearnWordModel]
    learned_count: int
    new_count: int
    review_count: int
    # 今日词单之外还能继续学的词，学完 15 个后用来“继续学习”。
    extra_words: list[LearnWordModel]


class ProgressModel(BaseModel):
    learned_today: int
    learned_total_today: int
    daily_goal: int
    workout_done: bool
    checked_in: bool
    streak: int


class SentenceItemModel(BaseModel):
    id: str
    word: str
    phonetic: str
    meaning: str
    sentence: str
    translation: str
    is_learned_today: bool


class SentencePlanModel(BaseModel):
    goal: int
    items: list[SentenceItemModel]
    learned_count: int


class LearnedTodayModel(BaseModel):
    day: str
    words: list[WordModel]
    sentences: list[SentenceItemModel]


class TodayModel(BaseModel):
    day: str
    word: WordModel
    queue: list[WordModel]
    learn: LearnModel
    sentences: SentencePlanModel
    progress: ProgressModel


class WorkoutCompleteRequest(BaseModel):
    minutes: int = Field(default=0, ge=0, le=180)


class WorkoutRecordModel(BaseModel):
    day: str
    plan_id: str
    title: str
    minutes: int
    created_at: str


class WorkoutHistoryModel(BaseModel):
    items: list[WorkoutRecordModel]


class UpdateMeRequest(BaseModel):
    # App 端按 24 个字素（grapheme）限制；这里放宽 code point 上限，
    # 避免 emoji 组合在前端能保存、后端却 422。
    display_name: str = Field(min_length=1, max_length=120)


class MeModel(BaseModel):
    id: int
    display_name: str


class StudyPlanModel(BaseModel):
    word_goal: int
    sentence_goal: int


class UpdateStudyPlanRequest(BaseModel):
    word_goal: int = Field(ge=5, le=50)
    sentence_goal: int = Field(ge=1, le=20)


class HealthModel(BaseModel):
    status: str
    service: str
