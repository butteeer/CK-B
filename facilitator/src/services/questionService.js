/**
 * Question Service
 * Lists single questions from all labs, for practice by question
 */

const fs = require('fs');
const path = require('path');
const logger = require('../utils/logger');

// The first topic whose pattern matches the question's concepts is used
const TOPICS = [
  ['Docker', /docker|oci|dockerfile/],
  ['Helm and Kustomize', /helm|kustomize/],
  ['Troubleshooting', /troubleshoot|debug/],
  ['Networking', /network|services?\b(?![- ]account)|ingress|dns|gateway|nodeport|clusterip/],
  ['Security', /security|rbac|secret|service.?account|role|privilege|seccomp|authorization|integrity/],
  ['Workloads', /\bjobs?\b|cronjob|multi-container|sidecar|init-container|lifecycle/],
  ['Storage', /storage|persistent|statefulset/],
  ['Scheduling', /scheduling|affinity|taint|toleration|priority|topology|disruption|node/],
  ['Observability', /probe|liveness|readiness|health|logging|monitoring|observability/],
  ['Configuration', /config|environment|resource|limit|quota|custom/],
  ['Workloads', /.*/]
];

// Of the virtual machines: a cluster, an older cluster to upgrade, and nodes without a cluster
const MACHINE_STATES = ['ready', 'upgrade', 'empty'];

const readJson = file => JSON.parse(fs.readFileSync(file, 'utf8'));
const inApp = (...parts) => path.join(process.cwd(), ...parts);

function getLabs() {
  return readJson(inApp('assets', 'exams', 'labs.json')).labs || [];
}

/**
 * Split an answers file into one section per question
 * @returns {Object} { [questionId]: { title, body } }
 */
function parseAnswers(markdown) {
  const sections = {};
  const parts = markdown.split(/^## Question (\d+)[ \t]*[:.-]?[ \t]*(.*)$/m);
  for (let i = 1; i < parts.length; i += 3) {
    sections[parts[i]] = { title: parts[i + 1].trim(), body: parts[i + 2].trim() };
  }
  return sections;
}

function readAssessment(lab) {
  const config = readJson(inApp(lab.assetPath, 'config.json'));
  const { questions } = readJson(inApp(lab.assetPath, config.questions || 'assessment.json'));
  return { config, questions };
}

/** Title and topic of a question. Most have no title of their own and get it from the answers file. */
function describe(question, labName, answer) {
  const searchText = (question.concepts || []).join(' ').toLowerCase();
  return {
    title: question.title || answer?.title || `${labName}, question ${question.id}`,
    topic: question.topic || TOPICS.find(([, pattern]) => pattern.test(searchText))[0]
  };
}

/**
 * Add the title and topic to the questions of a session
 * @param {Object} lab - The exam, or the info of a session
 * @param {Object} config - Content of the lab's config.json
 * @param {Array<Object>} questions
 * @returns {Array<Object>}
 */
function addTitles(lab, config, questions) {
  let answers = {};
  try {
    answers = parseAnswers(fs.readFileSync(inApp(config.answers), 'utf8'));
  } catch (error) {
    // The exam works without its answers
    logger.warn(`No titles from the answers of ${lab.id}`, { error: error.message });
  }
  return questions.map(question => ({ ...question, ...describe(question, lab.name, answers[question.id]) }));
}

function readLabQuestions(lab) {
  const { config, questions } = readAssessment(lab);
  const answers = parseAnswers(fs.readFileSync(inApp(config.answers), 'utf8'));

  return questions
    // "practice": false marks questions that need the result of another question.
    // The ID is passed to a shell command later, so only plain numbers are accepted.
    .filter(question => question.practice !== false && /^\d+$/.test(String(question.id)))
    .map(question => {
      const answer = answers[question.id];
      const { title, topic } = describe(question, lab.name, answer);
      return {
        lab,
        questionId: String(question.id),
        solution: answer?.body || '',
        // The state in which the virtual machines start. It goes to a shell command later.
        machines: question.needs === 'vm' ? MACHINE_STATES.find(state => state === question.start) || 'ready' : undefined,
        summary: {
          id: `${lab.id}-${question.id}`,
          title,
          question: question.question,
          topic,
          concepts: question.concepts || [],
          category: question.category || lab.category,
          difficulty: question.difficulty || lab.difficulty || 'Medium',
          source: question.source, // { name, url, license } when it is based on someone else's work
          needs: question.needs === 'vm' ? 'vm' : undefined, // Real nodes, see vmService.js
          points: (question.verification || []).reduce((sum, step) => sum + parseInt(step.weightage, 10), 0)
        }
      };
    });
}

/**
 * List the full exams. Labs marked practiceOnly are collections of single questions, not exams.
 * @returns {Array<Object>} Entries of labs.json, with the number of questions
 */
function listExams() {
  return getLabs().filter(lab => !lab.practiceOnly).map(lab => {
    try {
      return { ...lab, questionCount: readAssessment(lab).questions.length };
    } catch (error) {
      // One broken exam must not hide the others
      logger.error(`Error reading the questions of ${lab.id}`, { error: error.message });
      return lab;
    }
  });
}

/**
 * Find a full exam
 * @param {string} id - Lab ID, like "ckad-001"
 * @returns {Object|undefined} Entry of listExams
 */
const findExam = id => listExams().find(exam => exam.id === id);

/**
 * List all questions that can be practiced on their own
 * @returns {Array<Object>} Question summaries
 */
function listQuestions() {
  return getLabs().flatMap(readLabQuestions).map(entry => entry.summary);
}

/**
 * List the IDs of all questions, also of those that only exist in full exams
 * @returns {Array<string>}
 */
function listQuestionIds() {
  return getLabs().flatMap(lab => readAssessment(lab).questions.map(question => `${lab.id}-${question.id}`));
}

/**
 * Find one question
 * @param {string} id - ID from listQuestions, like "ckad-001-5"
 * @returns {Object|undefined} { lab, questionId, solution, machines, summary }
 */
function findQuestion(id) {
  if (typeof id !== 'string') return undefined;
  const lab = getLabs().find(candidate => id.startsWith(`${candidate.id}-`));
  return lab && readLabQuestions(lab).find(entry => entry.summary.id === id);
}

module.exports = {
  parseAnswers,
  addTitles,
  listExams,
  findExam,
  listQuestions,
  listQuestionIds,
  findQuestion
};
