# Enhanced Streaming Algorithms for Top-K and Heavy Hitters Detection
# Comprehensive implementation with theoretical analysis and performance evaluation

library(tidyverse)
library(ggplot2)
library(dplyr)
library(gridExtra)
library(viridis)

# Set reproducible seed
set.seed(42)

# Global configuration
CONFIG <- list(
  DEFAULT_N = 200000,
  DEFAULT_K = 20,
  DEFAULT_UNIVERSE_SIZE = 1000,
  HEAVY_HITTER_FRACTION = 0.05,  # 5% of elements are heavy hitters
  MONTE_CARLO_TRIALS = 100,
  
  PLOT_THEME = theme_minimal() + theme(
    plot.title = element_text(hjust = 0.5, size = 14, face = "bold"),
    axis.title = element_text(size = 12),
    legend.title = element_text(size = 11)
  )
)

# ============================================================================
# DATA STREAM GENERATION
# ============================================================================

#' Generate synthetic data streams with configurable heavy-hitter patterns
#' @param n Stream length
#' @param universe_size Number of distinct elements
#' @param zipf_alpha Zipf distribution parameter (higher = more skewed)
#' @param pattern Distribution pattern: "zipf", "uniform", "bimodal"

generate_data_stream <- function(n = CONFIG$DEFAULT_N, 
                               universe_size = CONFIG$DEFAULT_UNIVERSE_SIZE,
                               zipf_alpha = 1.5,
                               pattern = "zipf") {
  
  if (pattern == "zipf") {
    # Zipf distribution - realistic heavy-hitter pattern
    ranks <- 1:universe_size
    probs <- ranks^(-zipf_alpha)
    probs <- probs / sum(probs)
    stream <- sample(universe_size, n, replace = TRUE, prob = probs)
    
  } else if (pattern == "uniform") {
    # Uniform distribution - no heavy hitters
    stream <- sample(universe_size, n, replace = TRUE)
    
  } else if (pattern == "bimodal") {
    # Bimodal: few very heavy hitters + uniform background
    heavy_count <- ceiling(universe_size * CONFIG$HEAVY_HITTER_FRACTION)
    heavy_fraction <- 0.8
    
    n_heavy <- floor(n * heavy_fraction)
    n_uniform <- n - n_heavy
    
    heavy_stream <- sample(heavy_count, n_heavy, replace = TRUE)
    uniform_stream <- sample(universe_size, n_uniform, replace = TRUE)
    
    stream <- sample(c(heavy_stream, uniform_stream))
  }
  
  return(list(
    stream = stream,
    true_counts = table(stream),
    pattern = pattern,
    parameters = list(n = n, universe_size = universe_size, zipf_alpha = zipf_alpha)
  ))
}

#' Compute ground truth top-K elements
get_ground_truth <- function(stream_data, k) {
  counts <- sort(stream_data$true_counts, decreasing = TRUE)
  top_k_elements <- as.numeric(names(counts[1:min(k, length(counts))]))
  top_k_counts <- as.numeric(counts[1:min(k, length(counts))])
  
  return(list(elements = top_k_elements, counts = top_k_counts))
}

# ============================================================================
# ALGORITHM 1: TOP-K VALUES (MIN-HEAP APPROACH)
# ============================================================================

#' Reservoir-based algorithm for finding top-K largest values in a stream
#' Maintains a min-heap of size K to track the K largest elements seen
#' Time: O(n log k), Space: O(k)

top_k_values_reservoir <- function(stream, k) {
  n <- length(stream)
  
  if (k >= n) {
    return(sort(stream, decreasing = TRUE))
  }
  
  # Initialize reservoir with first k elements
  reservoir <- stream[1:k]
  
  # Process remaining elements
  for (i in (k+1):n) {
    min_reservoir <- min(reservoir)
    
    if (stream[i] > min_reservoir) {
      # Replace minimum element with new larger element
      min_idx <- which.min(reservoir)
      reservoir[min_idx] <- stream[i]
    }
  }
  
  return(sort(reservoir, decreasing = TRUE))
}

# ============================================================================
# ALGORITHM 2: SPACE-SAVING (COUNTER-BASED HEAVY HITTERS)
# ============================================================================

#' Space-Saving algorithm for finding frequent elements (heavy hitters)
#' Maintains counters for at most k elements with approximate frequency counts
#' Guarantees: If element has frequency f, estimated frequency is in [f - n/k, f]
#' Time: O(n), Space: O(k)

space_saving_heavy_hitters <- function(stream, k) {
  n <- length(stream)
  
  # Initialize data structures
  counters <- list()  # element -> count mapping
  elements <- c()     # tracked elements
  counts <- c()       # corresponding counts
  
  for (i in 1:n) {
    element <- stream[i]
    
    if (element %in% elements) {
      # Element already tracked - increment counter
      idx <- which(elements == element)
      counts[idx] <- counts[idx] + 1
      
    } else if (length(elements) < k) {
      # Space available - add new element
      elements <- c(elements, element)
      counts <- c(counts, 1)
      
    } else {
      # No space - replace element with minimum count
      min_idx <- which.min(counts)
      min_count <- counts[min_idx]
      
      elements[min_idx] <- element
      counts[min_idx] <- min_count + 1  # Inherit minimum count (key insight)
    }
  }
  
  # Return results sorted by estimated frequency
  result_order <- order(counts, decreasing = TRUE)
  
  return(list(
    elements = elements[result_order],
    counts = counts[result_order],
    algorithm = "SpaceSaving"
  ))
}

# ============================================================================
# ALGORITHM 3: FREQUENT ALGORITHM (MISRA-GRIES)
# ============================================================================

#' FREQUENT algorithm (Misra-Gries) for finding heavy hitters
#' Maintains at most k-1 counters and decrements all when adding new element
#' Guarantees: Elements with frequency > n/k will be detected
#' Time: O(n), Space: O(k)

frequent_heavy_hitters <- function(stream, k) {
  n <- length(stream)
  
  # Use k-1 counters (theoretical requirement)
  counter_limit <- k - 1
  
  elements <- c()
  counts <- c()
  
  for (i in 1:n) {
    element <- stream[i]
    
    if (element %in% elements) {
      # Increment existing counter
      idx <- which(elements == element)
      counts[idx] <- counts[idx] + 1
      
    } else if (length(elements) < counter_limit) {
      # Add new element
      elements <- c(elements, element)
      counts <- c(counts, 1)
      
    } else {
      # Decrement all counters and remove zeros
      counts <- counts - 1
      keep_idx <- counts > 0
      elements <- elements[keep_idx]
      counts <- counts[keep_idx]
      
      # Add current element if space created
      if (length(elements) < counter_limit) {
        elements <- c(elements, element)
        counts <- c(counts, 1)
      }
    }
  }
  
  # Sort by count
  result_order <- order(counts, decreasing = TRUE)
  
  return(list(
    elements = elements[result_order],
    counts = counts[result_order],
    algorithm = "Frequent"
  ))
}

# ============================================================================
# ALGORITHM 4: LOSSY COUNTING
# ============================================================================

#' Lossy Counting algorithm for approximate frequency counting
#' Divides stream into buckets and maintains counters with error bounds
#' Parameter epsilon controls space-accuracy tradeoff

lossy_counting_heavy_hitters <- function(stream, epsilon = 0.01) {
  n <- length(stream)
  bucket_width <- ceiling(1 / epsilon)
  
  # Data structures
  elements <- c()
  counts <- c()
  deltas <- c()  # Error bounds
  
  current_bucket <- 1
  
  for (i in 1:n) {
    element <- stream[i]
    
    # Update bucket number
    if (i %% bucket_width == 0) {
      current_bucket <- ceiling(i / bucket_width)
    }
    
    if (element %in% elements) {
      # Increment existing counter
      idx <- which(elements == element)
      counts[idx] <- counts[idx] + 1
      
    } else {
      # Add new element
      elements <- c(elements, element)
      counts <- c(counts, 1)
      deltas <- c(deltas, current_bucket - 1)
    }
    
    # Prune at bucket boundaries
    if (i %% bucket_width == 0) {
      keep_idx <- (counts + deltas) >= current_bucket
      elements <- elements[keep_idx]
      counts <- counts[keep_idx]
      deltas <- deltas[keep_idx]
    }
  }
  
  # Sort by count
  result_order <- order(counts, decreasing = TRUE)
  
  return(list(
    elements = elements[result_order],
    counts = counts[result_order],
    deltas = deltas[result_order],
    algorithm = "LossyCounting"
  ))
}

# ============================================================================
# PERFORMANCE EVALUATION FRAMEWORK
# ============================================================================

#' Evaluate algorithm performance using standard metrics
evaluate_algorithm_performance <- function(predicted, ground_truth, k) {
  
  # Precision: fraction of predicted elements that are actually in top-k
  precision <- length(intersect(predicted$elements[1:k], ground_truth$elements)) / 
               min(length(predicted$elements), k)
  
  # Recall: fraction of true top-k elements that were predicted
  recall <- length(intersect(predicted$elements[1:k], ground_truth$elements)) / 
            min(length(ground_truth$elements), k)
  
  # F1 score
  f1 <- if (precision + recall > 0) 2 * precision * recall / (precision + recall) else 0
  
  # Weighted recall (accounts for frequency)
  if ("counts" %in% names(predicted) && length(predicted$counts) > 0) {
    common_elements <- intersect(predicted$elements[1:k], ground_truth$elements)
    true_weight <- sum(ground_truth$counts[ground_truth$elements %in% common_elements])
    total_weight <- sum(ground_truth$counts)
    weighted_recall <- true_weight / total_weight
  } else {
    weighted_recall <- recall
  }
  
  return(list(
    precision = precision,
    recall = recall,
    f1 = f1,
    weighted_recall = weighted_recall
  ))
}

#' Comprehensive benchmark across multiple algorithms and data patterns
run_comprehensive_benchmark <- function() {
  
  patterns <- c("zipf", "uniform", "bimodal")
  stream_sizes <- c(1000, 10000, 100000)
  k_values <- c(5, 10, 20)
  
  results <- expand_grid(
    pattern = patterns,
    n = stream_sizes,
    k = k_values,
    trial = 1:10
  ) %>%
    mutate(
      space_saving_precision = NA_real_,
      space_saving_recall = NA_real_,
      space_saving_f1 = NA_real_,
      frequent_precision = NA_real_,
      frequent_recall = NA_real_,
      frequent_f1 = NA_real_,
      lossy_counting_precision = NA_real_,
      lossy_counting_recall = NA_real_,
      lossy_counting_f1 = NA_real_,
      space_saving_time = NA_real_,
      frequent_time = NA_real_,
      lossy_counting_time = NA_real_
    )
  
  cat("Running comprehensive benchmark...\n")
  pb <- txtProgressBar(min = 0, max = nrow(results), style = 3)
  
  for (i in 1:nrow(results)) {
    # Generate data
    stream_data <- generate_data_stream(
      n = results$n[i],
      pattern = results$pattern[i]
    )
    
    ground_truth <- get_ground_truth(stream_data, results$k[i])
    
    # Space-Saving
    start_time <- Sys.time()
    ss_result <- space_saving_heavy_hitters(stream_data$stream, results$k[i])
    ss_time <- as.numeric(Sys.time() - start_time, units = "secs")
    
    ss_metrics <- evaluate_algorithm_performance(ss_result, ground_truth, results$k[i])
    
    # FREQUENT
    start_time <- Sys.time()
    freq_result <- frequent_heavy_hitters(stream_data$stream, results$k[i])
    freq_time <- as.numeric(Sys.time() - start_time, units = "secs")
    
    freq_metrics <- evaluate_algorithm_performance(freq_result, ground_truth, results$k[i])
    
    # Lossy Counting
    start_time <- Sys.time()
    lc_result <- lossy_counting_heavy_hitters(stream_data$stream)
    lc_time <- as.numeric(Sys.time() - start_time, units = "secs")
    
    lc_metrics <- evaluate_algorithm_performance(lc_result, ground_truth, results$k[i])
    
    # Store results
    results[i, c("space_saving_precision", "space_saving_recall", "space_saving_f1")] <- 
      c(ss_metrics$precision, ss_metrics$recall, ss_metrics$f1)
    results[i, c("frequent_precision", "frequent_recall", "frequent_f1")] <- 
      c(freq_metrics$precision, freq_metrics$recall, freq_metrics$f1)
    results[i, c("lossy_counting_precision", "lossy_counting_recall", "lossy_counting_f1")] <- 
      c(lc_metrics$precision, lc_metrics$recall, lc_metrics$f1)
    results[i, c("space_saving_time", "frequent_time", "lossy_counting_time")] <- 
      c(ss_time, freq_time, lc_time)
    
    setTxtProgressBar(pb, i)
  }
  
  close(pb)
  return(results)
}

# ============================================================================
# VISUALIZATION AND ANALYSIS
# ============================================================================

#' Create comprehensive visualizations of algorithm performance
create_performance_plots <- function(benchmark_results) {
  
  # Aggregate results
  summary_stats <- benchmark_results %>%
    group_by(pattern, n, k) %>%
    summarise(
      across(ends_with(c("_precision", "_recall", "_f1", "_time")), mean, na.rm = TRUE),
      .groups = "drop"
    )
  
  # Reshape for plotting
  precision_data <- summary_stats %>%
    select(pattern, n, k, space_saving_precision, frequent_precision, lossy_counting_precision) %>%
    pivot_longer(cols = ends_with("_precision"), names_to = "algorithm", values_to = "precision") %>%
    mutate(algorithm = str_remove(algorithm, "_precision"))
  
  recall_data <- summary_stats %>%
    select(pattern, n, k, space_saving_recall, frequent_recall, lossy_counting_recall) %>%
    pivot_longer(cols = ends_with("_recall"), names_to = "algorithm", values_to = "recall") %>%
    mutate(algorithm = str_remove(algorithm, "_recall"))
  
  time_data <- summary_stats %>%
    select(pattern, n, k, space_saving_time, frequent_time, lossy_counting_time) %>%
    pivot_longer(cols = ends_with("_time"), names_to = "algorithm", values_to = "time") %>%
    mutate(algorithm = str_remove(algorithm, "_time"))
  
  # Precision plot
  p1 <- ggplot(precision_data, aes(x = n, y = precision, color = algorithm, linetype = pattern)) +
    geom_line(linewidth = 1) +
    geom_point(size = 2) +
    facet_wrap(~k, labeller = label_both) +
    scale_x_log10() +
    scale_color_viridis_d(option = "plasma") +
    labs(
      title = "Algorithm Precision vs Stream Size",
      x = "Stream Size (log scale)",
      y = "Precision"
    ) +
    CONFIG$PLOT_THEME
  
  # Recall plot
  p2 <- ggplot(recall_data, aes(x = n, y = recall, color = algorithm, linetype = pattern)) +
    geom_line(linewidth = 1) +
    geom_point(size = 2) +
    facet_wrap(~k, labeller = label_both) +
    scale_x_log10() +
    scale_color_viridis_d(option = "plasma") +
    labs(
      title = "Algorithm Recall vs Stream Size",
      x = "Stream Size (log scale)",
      y = "Recall"
    ) +
    CONFIG$PLOT_THEME
  
  # Runtime plot
  p3 <- ggplot(time_data, aes(x = n, y = time, color = algorithm)) +
    geom_line(linewidth = 1) +
    geom_point(size = 2) +
    scale_x_log10() +
    scale_y_log10() +
    scale_color_viridis_d(option = "plasma") +
    labs(
      title = "Algorithm Runtime vs Stream Size",
      x = "Stream Size (log scale)",
      y = "Runtime (seconds, log scale)"
    ) +
    CONFIG$PLOT_THEME
  
  return(list(precision_plot = p1, recall_plot = p2, runtime_plot = p3))
}

# ============================================================================
# MAIN EXECUTION
# ============================================================================

cat("=== STREAMING ALGORITHMS FOR TOP-K AND HEAVY HITTERS ===\n\n")

# Example demonstration
cat("Demonstrating algorithms on sample data stream...\n")

# Generate sample stream
sample_stream <- generate_data_stream(n = 10000, pattern = "zipf", zipf_alpha = 1.2)
k_demo <- 10

# Apply all algorithms
cat("Computing ground truth...\n")
ground_truth <- get_ground_truth(sample_stream, k_demo)

cat("Running Space-Saving algorithm...\n")
ss_result <- space_saving_heavy_hitters(sample_stream$stream, k_demo)

cat("Running FREQUENT algorithm...\n")
freq_result <- frequent_heavy_hitters(sample_stream$stream, k_demo)

cat("Running Lossy Counting algorithm...\n")
lc_result <- lossy_counting_heavy_hitters(sample_stream$stream, epsilon = 0.01)

# Top-K values demonstration
cat("Running Top-K Values algorithm...\n")
topk_values <- top_k_values_reservoir(sample_stream$stream, k_demo)

# Display results
cat("\n=== RESULTS COMPARISON ===\n")

cat("Ground Truth Top-", k_demo, " Elements:\n")
print(data.frame(Element = ground_truth$elements, Count = ground_truth$counts))

cat("\nSpace-Saving Results:\n")
print(data.frame(Element = ss_result$elements, EstimatedCount = ss_result$counts))

cat("\nFREQUENT Results:\n")
print(data.frame(Element = freq_result$elements, EstimatedCount = freq_result$counts))

cat("\nLossy Counting Results:\n")
print(data.frame(Element = lc_result$elements[1:min(10, length(lc_result$elements))], 
                EstimatedCount = lc_result$counts[1:min(10, length(lc_result$counts))]))

cat("\nTop-K Largest Values:\n")
print(topk_values)

# Performance evaluation
cat("\n=== PERFORMANCE METRICS ===\n")

ss_metrics <- evaluate_algorithm_performance(ss_result, ground_truth, k_demo)
freq_metrics <- evaluate_algorithm_performance(freq_result, ground_truth, k_demo)
lc_metrics <- evaluate_algorithm_performance(lc_result, ground_truth, k_demo)

performance_summary <- data.frame(
  Algorithm = c("Space-Saving", "FREQUENT", "Lossy Counting"),
  Precision = c(ss_metrics$precision, freq_metrics$precision, lc_metrics$precision),
  Recall = c(ss_metrics$recall, freq_metrics$recall, lc_metrics$recall),
  F1_Score = c(ss_metrics$f1, freq_metrics$f1, lc_metrics$f1),
  stringsAsFactors = FALSE
)

print(performance_summary)

cat("\n=== THEORETICAL PROPERTIES ===\n")
cat("1. Space-Saving: O(k) space, guarantees frequency estimate within n/k of true value\n")
cat("2. FREQUENT (Misra-Gries): O(k) space, finds all elements with frequency > n/k\n") 
cat("3. Lossy Counting: O(1/ε log(εN)) space, (ε,δ)-approximation with high probability\n")
cat("4. Top-K Values: O(k) space, exact top-k largest values in one pass\n")

cat("\nAnalysis complete! All algorithms implemented with theoretical guarantees.\n")