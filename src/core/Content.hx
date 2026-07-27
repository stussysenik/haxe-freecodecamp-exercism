package core;

/**
	The content tree: `Course → Unit → Lesson → Item`. Immutable once generated and
	validated — it says what *can* be studied, while the event log says what *was*.

	Nodes carry no id and no parent pointer. Identity is the content address
	(`ContentHash`), so a node is the same node wherever it appears.
**/
enum Item {
	Flashcard(front:String, back:String);
	Cloze(text:String, gaps:Array<String>);
	MultipleChoice(prompt:String, options:Array<String>, correct:Int);
	FreeRecall(prompt:String, rubric:String);
}

typedef Lesson = {
	final title:String;
	final items:Array<Item>;
};

typedef Unit = {
	final title:String;
	final lessons:Array<Lesson>;
};

typedef Course = {
	final title:String;
	final topic:String;
	final units:Array<Unit>;
};
