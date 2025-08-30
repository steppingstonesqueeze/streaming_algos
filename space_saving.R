# Here, we want to find the top K heavy hitters in a stream -- the K most frequent

# came up with this 2/23 and now find out from cormode ppt that it is called Space Saving and is one of the most efficient for counter-type heavy hitters!

require(dplyr)

set.seed(10101)

set_data_params <- function() {
    N <<- 2000000
    K <<- 10
    maxval <<- 100
}

gen_data_stream <- function(N) {
  
    #data_stream <- sample(maxval, N, replace = T) # to ensure multiples exist!
  
    # choose an example w very clear big shots
    rand_frac <- 0.01
    N_rand <- round(N*rand_frac)
    
    N_others <- N - N_rand
    
    sample1 <- sample(20, N_others, replace = T) # the first 20 numbers are all heavy hitters depending on N
    sample2 <- sample(100, N_rand, replace = T) # then random
    
    data_stream <- c(sample1, sample1)
   
    return(data_stream)

}

gen_data_stream_counts <- function(data_stream) {

    data_stream_t <- tibble(val = data_stream)

    # counts
    data_stream_t_counts <- data_stream_t %>%
    group_by(val) %>%
    summarise(n = n()) %>%
    arrange(desc(n))
  
    return(data_stream_t_counts)
}

compute_heavy_hitters <- function(data_stream, N, K) {

    reservoir <- numeric(length = K)
    reservoir_position <- numeric(length = K)
    valcount <- numeric(length = K)

    # first element is always added
    reservoir[1] <- data_stream[1]
    reservoir_position[1] <- 1 
    valcount[1] <- 1

    for (i in 2:N) {
# first, we fill up the reservoir with K distinct elements 
        if ((0 %in% reservoir)) {
            if (!(data_stream[i] %in% reservoir)) {
        # this is an element the reservoir presently does not have, add it
                current_nonzero_length <- length(reservoir[reservoir != 0])
                reservoir[current_nonzero_length+1] <- data_stream[i]
                reservoir_position[current_nonzero_length+1] <- i
                valcount[current_nonzero_length+1] <- 1
        } else {
        # reservoir has this element, simply update its position value
                ele_pos <- which(reservoir == data_stream[i])
                reservoir_position[ele_pos] <- i # updated position 
                valcount[ele_pos] <- valcount[ele_pos] + 1 # add 1 to the count of that element
        }
        } else {
        # we have K elements in the reservoir 

            if (!(data_stream[i] %in% reservoir)) {

                min_valcount <- min(valcount)   
                min_valcount_pos <- which(valcount == min_valcount)

                # need to improve on this
                # problem is : any min ejected, new val comes in at 1; and forever a cycle forms!
                if (length(min_valcount_pos) == 1) { # unique min element 
                  valcount[min_valcount_pos] <- valcount[min_valcount_pos] - 1 # decrement only its counter
                  if (valcount[min_valcount_pos] == 0) { # now if its counter down to zero, KILL IT
                    
                    ejection_pos <- min_valcount_pos
                  }
                } # if not - more than one min, do not do anything ; also if there is a unique min
                # but its decremented counter >= 1, do nothing
            
                # how about we stll only eject with a prob that depends on last reservoir pos for this item
                #proba <- min(((i - reservoir_position[ejection_pos]) / i), ((N-i)/N))
                
                #if (runif(1, 0, 1) <= proba) {
                #} # eject

                # check for a valid ejection_pos - then eject that item and insert the current item in the stream
                if (ejection_pos != 0) {
                  reservoir[ejection_pos] <- data_stream[i]
                  reservoir_position[ejection_pos] <- i
                  valcount[ejection_pos] <- 1
                } 

               # } # check if min of valcount is 1 ; else do not kick out
                
            } else {
        # the reservoir is full and element exists, simply update its position
                ele_pos <- which(reservoir == data_stream[i])
                reservoir_position[ele_pos] <- i # updated position 
                valcount[ele_pos] <- valcount[ele_pos] + 1 # add 1 to the count of that element
            }
        }
    
        # reset ejection_pos to 0 
        ejection_pos <- 0
    
        if (i %% 100000 == 0) {
            cat("reservoir : ", reservoir, "\n")
            cat("valcount  : ", valcount, "\n")
        }

    } # loop over stream of elements
  
    final_list <- list(reservoir = reservoir, reservoir_position = reservoir_position,
                       valcount = valcount)
}

# Main code !

set_data_params()

data_stream <- gen_data_stream(N)

data_stream_t_counts <- gen_data_stream_counts(data_stream)

# shuffle for fun
data_stream <- sample(data_stream, N, replace = F)

heavy_hitters <- compute_heavy_hitters(data_stream, N, K)

reservoir <- heavy_hitters$reservoir
reservoir_position <- heavy_hitters$reservoir_position
valcount <- heavy_hitters$valcount

# output
cat("Top ", K, " heavy hitters are : ", reservoir, "\n")
